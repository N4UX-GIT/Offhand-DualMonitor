"""Check DefaultUI++ Forever releases against reviewed packages."""
import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tempfile
from urllib.request import Request, urlopen
import zipfile

PROJECT = 1823748
FOREVER = 88568
FILES = f"https://www.curseforge.com/api/v1/mods/{PROJECT}/files"
ROOT = Path(__file__).resolve().parents[1]
ADAPTER = ROOT / "Bridges/DefaultUIPlusPlus/Layout.lua"
REVIEWED = {
    "0.8.7": (10435982, "1ddcd196129fcae182859a08dbedc9ee71aa43c22003fc11d1de465a152a986a"),
    "0.8.8": (10602663, "3c75458ee8927e57953c2154e9a67156b09b0c7b64b01472abbe96279fc88771"),
}
VERSION = r"\d+\.\d+\.\d+"
RUNTIME_EXTENSIONS = {".lua", ".toc", ".xml"}


def reviewed():
    match = re.search(r'local transfer = \{[^\n]*version = "(' + VERSION + ')"',
                      ADAPTER.read_text(encoding="utf-8"))
    if not match or match[1] not in REVIEWED:
        raise ValueError("Pin the current reviewed DefaultUI++ adapter version and CurseForge ZIP.")
    return match[1]


def fetch(url, limit):
    request = Request(url, headers={"User-Agent": "Offhand-release-check"})
    with urlopen(request, timeout=15) as response:
        if not response.geturl().startswith("https://"):
            raise ValueError("DefaultUI++ download redirected outside HTTPS.")
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError("DefaultUI++ response exceeded the expected size.")
    return data


def published(payload):
    rows = payload.get("data") if isinstance(payload, dict) else None
    if not isinstance(rows, list) or any(not isinstance(row, dict) for row in rows):
        raise ValueError("Unexpected CurseForge DefaultUI++ file metadata.")
    candidates = [row for row in rows
                  if row.get("projectId") == PROJECT and row.get("releaseType") == 1
                  and FOREVER in (row.get("gameVersionTypeIds") or [])
                  and not row.get("isEarlyAccessContent")]
    if not candidates:
        raise ValueError("No stable DefaultUI++ Forever file in the published file list.")
    if any(type(row.get("id")) is not int or not isinstance(row.get("dateCreated"), str)
           for row in candidates):
        raise ValueError("Missing DefaultUI++ Forever file identity or publication date.")
    latest = max(candidates, key=lambda row: (row["dateCreated"], row["id"]))
    match = re.fullmatch(r"DefaultUIPlusPlus-v?(" + VERSION + r")\.zip", latest.get("fileName") or "")
    if not match:
        raise ValueError(f"Review the ZIP name for CurseForge file {latest['id']}.")
    return match[1], latest["id"]


def archive(version):
    file_id, expected = REVIEWED[version]
    major, minor = divmod(file_id, 1000)
    url = f"https://edge.forgecdn.net/files/{major}/{minor}/DefaultUIPlusPlus-v{version}.zip"
    data = fetch(url, 32 * 1024 * 1024)
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError(f"DefaultUI++ {version} CurseForge ZIP differs from the reviewed SHA-256.")
    return data


def check(*, verify_archive=True):
    expected = reviewed()
    current, file_id = published(json.loads(fetch(FILES + "?pageIndex=0&pageSize=50", 1024 * 1024)))
    if (current, file_id) != (expected, REVIEWED[expected][0]):
        raise ValueError(f"DefaultUI++ {current} (CurseForge file {file_id}) differs from reviewed "
                         f"{expected} (file {REVIEWED[expected][0]}). Review per docs/DPP-UPDATES.md.")
    data = archive(current) if verify_archive else None
    detail = "verified ZIP SHA-256" if verify_archive else "metadata only"
    print(f"DefaultUI++ {current} matches reviewed Forever file {file_id} ({detail}).", flush=True)
    return data


def replay(data):
    # Only the exact, digest-verified published archive can reach this path.
    with tempfile.TemporaryDirectory() as directory, zipfile.ZipFile(io.BytesIO(data)) as package:
        package.extractall(directory)
        subprocess.run([sys.executable, str(ROOT / "scripts/dpp-mainhand-qa/stock.py"),
                        str(Path(directory) / "DefaultUIPlusPlus")], cwd=ROOT, check=True)


def runtime_path(path):
    return (path.parts and re.fullmatch(r"DefaultUIPlusPlus(?:_[A-Za-z0-9_]+)?", path.parts[0])
            and path.suffix.lower() in RUNTIME_EXTENSIONS)


def zip_runtime(data):
    with zipfile.ZipFile(data) as package:
        files = {}
        total = 0
        for entry in package.infolist():
            path = PurePosixPath(entry.filename.replace("\\", "/"))
            if entry.is_dir() or not runtime_path(path):
                continue
            total += entry.file_size
            name = path.as_posix().lower()
            if ".." in path.parts or name in files or total > 16 * 1024 * 1024:
                raise ValueError(f"Unexpected DefaultUI++ archive entry: {entry.filename}")
            files[name] = hashlib.sha256(package.read(entry)).hexdigest()
    if "defaultuiplusplus/defaultuiplusplus.toc" not in files:
        raise ValueError("Archive has no DefaultUI++ core manifest.")
    return files


def installed_runtime(addons):
    files = {}
    for module in sorted(addons.glob("DefaultUIPlusPlus*")):
        if not module.is_dir():
            continue
        for path in module.rglob("*"):
            relative = PurePosixPath(path.relative_to(addons).as_posix())
            if path.is_file() and runtime_path(relative):
                files[relative.as_posix().lower()] = hashlib.sha256(path.read_bytes()).hexdigest()
    return files


def show_changes(reference, candidate):
    for name in sorted(reference.keys() | candidate.keys()):
        if name not in reference:
            print(f"Added: {name}")
        elif name not in candidate:
            print(f"Missing: {name}")
        elif reference[name] != candidate[name]:
            print(f"Changed: {name}")
    return reference != candidate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--warn-only", action="store_true", help="Check published metadata and warn in ordinary CI")
    mode.add_argument("--replay", action="store_true", help="Verify the published ZIP and replay its stock solver")
    mode.add_argument("--installed", type=Path, help="Compare an Interface/AddOns folder with its reviewed DPP ZIP")
    mode.add_argument("--compare", type=Path, help="List Lua, XML and manifest changes in a candidate ZIP without running it")
    parser.add_argument("--baseline", choices=sorted(REVIEWED), help="Reviewed reference version for --compare")
    args = parser.parse_args()
    if args.baseline and not args.compare:
        parser.error("--baseline requires --compare")
    try:
        if args.installed:
            manifest = args.installed / "DefaultUIPlusPlus" / "DefaultUIPlusPlus.toc"
            match = re.search(r"^## Version:[ \t]*v?(" + VERSION + r")[ \t]*$",
                              manifest.read_text(encoding="utf-8-sig"), re.M)
            if not match or match[1] not in REVIEWED:
                raise ValueError("Installed DefaultUI++ has no reviewed Forever ZIP.")
            reference = zip_runtime(io.BytesIO(archive(match[1])))
            if show_changes(reference, installed_runtime(args.installed)):
                raise ValueError(f"Installed DefaultUI++ differs from the reviewed {match[1]} ZIP.")
            print(f"Installed DefaultUI++ {match[1]} Lua, XML and manifests match the reviewed ZIP.")
        elif args.compare:
            baseline = args.baseline or reviewed()
            reference = zip_runtime(io.BytesIO(archive(baseline)))
            if not show_changes(reference, zip_runtime(args.compare)):
                print("No Lua, XML or manifest changes.")
        else:
            data = check(verify_archive=not args.warn_only)
            if args.replay:
                replay(data)
        return 0
    except (OSError, ValueError, TypeError, subprocess.CalledProcessError, zipfile.BadZipFile) as error:
        if not args.warn_only:
            print(f"DefaultUI++ release check failed: {error}", file=sys.stderr)
            return 1
        print(f"::warning::DefaultUI++ release check needs review. {error}")
        return 0


if __name__ == "__main__":
    sys.exit(main())
