"""Check the reviewed Forever bag and chat releases and replay zone behavior."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from urllib.request import Request, urlopen
from zipfile import BadZipFile, ZipFile

ROOT = Path(__file__).resolve().parents[1]
FOREVER = 88568
REVIEWED = (
    ("Baganator", 914482, 878, 10537166, "85f0a11b1824d34de5f0ce59f4bab6b0846b9a290a7158bcd34359490fd1cba1"),
    ("Baganator", 914482, 879, 10692411, "50245aa6b61cc02202a78ccb6427763506ca2976e15547a432afcad5f371fa7d"),
    ("Syndicator", 988370, 296, 10457115, "4c1dd25119d40c6d83553afce170dbaba4657555cb1d8f839b51d775e02ea80f"),
    ("Chattynator", 1273281, 250, 10366901, "892f6549d3e968c4fda29eeecfcc9a705836180492ad709801900c8ba8c23657"),
    ("Chattynator", 1273281, 251, 10688436, "aeb995e9260ef27bf013599ac41e3b361f54f31bc6ccc0a7e29f5f91c9aa1734"),
)
RUNTIME = {".lua", ".toc", ".xml"}


def fetch(url, limit):
    with urlopen(Request(url, headers={"User-Agent": "Offhand-release-check"}), timeout=15) as response:
        if not response.geturl().startswith("https://"):
            raise ValueError("Provider request redirected outside HTTPS")
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError("Provider response exceeded its expected size")
    return data


def current_forever_file(project):
    url = f"https://www.curseforge.com/api/v1/mods/{project}/files?pageIndex=0&pageSize=50"
    data = json.loads(fetch(url, 1024 * 1024))["data"]
    candidates = [row for row in data if row.get("projectId") == project
                  and row.get("releaseType") == 1 and FOREVER in (row.get("gameVersionTypeIds") or [])
                  and not row.get("isEarlyAccessContent")]
    if not candidates:
        raise ValueError(f"No stable Forever file for project {project}")
    return max(candidates, key=lambda row: (row["dateCreated"], row["id"]))


def check_latest(name, project, version, file_id, digest):
    filename = f"{name}-{version}.zip"
    latest = current_forever_file(project)
    if latest["id"] != file_id or latest["fileName"] != filename:
        raise ValueError(f"{name} has an unreviewed Forever file {latest['id']} ({latest['fileName']})")


def check(name, project, version, file_id, digest):
    filename = f"{name}-{version}.zip"
    folder, file = divmod(file_id, 1000)
    data = fetch(f"https://edge.forgecdn.net/files/{folder}/{file}/{filename}", 8 * 1024 * 1024)
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError(f"{name} file {file_id} does not match the reviewed SHA-256")
    print(f"{name} {version} matches reviewed Forever file {file_id}.", flush=True)
    return ZipFile(io.BytesIO(data))


def compare_installed(archive, name, addons):
    expected = {Path(entry.filename) for entry in archive.infolist()
                if not entry.is_dir() and entry.filename.startswith(f"{name}/")
                and Path(entry.filename).suffix in RUNTIME}
    live = {path.relative_to(addons) for path in (addons / name).rglob("*")
            if path.is_file() and path.suffix in RUNTIME}
    changes = expected ^ live
    changes.update(path for path in expected & live
                   if (addons / path).read_bytes() != archive.read(path.as_posix()))
    if not expected or changes:
        raise ValueError(f"{name} installed runtime differs: {', '.join(sorted(map(str, changes))) or 'empty archive'}")
    print(f"{name}: {len(expected)} installed runtime files match the archive.", flush=True)


def replay(chat_archive):
    lua = shutil.which("lua") or shutil.which("lua.exe")
    if not lua:
        raise ValueError("Lua 5.1 is required for the provider replay")
    source = chat_archive.read("Chattynator/Display/Main.lua").decode("utf-8-sig").replace("\r\n", "\n")
    vendor_saves = ["local addonTable = ..."]
    for method in ("SavePosition", "SaveSize"):
        pattern = rf"^function addonTable\.Display\.ChatFrameMixin:{method}\(\).*?^end$"
        match = re.search(pattern, source, re.MULTILINE | re.DOTALL)
        if not match:
            raise ValueError(f"Chattynator changed the {method} contract")
        vendor_saves.append(match.group())
    with tempfile.TemporaryDirectory(prefix="offhand-zone-provider-") as directory:
        vendor = Path(directory) / "vendor-saves.lua"
        vendor.write_text("\n".join(vendor_saves), encoding="utf-8")
        subprocess.run([lua, "tests/workspace-chattynator.lua", str(vendor)], cwd=ROOT, check=True)


def review(addons, run_tests):
    failures = []
    errors = (ValueError, OSError, KeyError, TypeError, BadZipFile, subprocess.CalledProcessError)
    for name in dict.fromkeys(row[0] for row in REVIEWED):
        pins = {row[2]: row for row in REVIEWED if row[0] == name}
        try:
            check_latest(*pins[max(pins)])
        except errors as exc:
            failures.append(f"{name} latest: {exc}")
        installed = None
        if addons:
            try:
                toc = (addons / name / f"{name}.toc").read_text(encoding="utf-8-sig")
                versions = re.findall(r"(?mi)^##[ \t]*Version:[ \t]*(\d+)[ \t]*$", toc)
                if len(versions) != 1 or int(versions[0]) not in pins:
                    raise ValueError(f"unreviewed or ambiguous installed version {versions}")
                installed = int(versions[0])
            except errors as exc:
                failures.append(f"{name} installed: {exc}")
        # Check only pinned archives. Drift must fail the gate, but never
        # suppress evidence from the other providers or trigger a new replay.
        for version, entry in pins.items():
            try:
                with check(*entry) as archive:
                    if version == installed:
                        try:
                            compare_installed(archive, name, addons)
                        except errors as exc:
                            failures.append(f"{name} {version} installed: {exc}")
                    if name == "Chattynator" and run_tests:
                        replay(archive)
            except errors as exc:
                failures.append(f"{name} {version}: {exc}")
    if run_tests:
        for test in ("workspace-zones.lua", "baganator-persistence.lua", "bridge-baganator-seam.lua"):
            try:
                subprocess.run(["lua", f"tests/{test}"], cwd=ROOT, check=True)
            except errors as exc:
                failures.append(f"{test}: {exc}")
    return failures


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--installed-addons", type=Path, help="Compare an installed Interface/AddOns directory")
    parser.add_argument("--replay", action="store_true")
    args = parser.parse_args()
    failures = review(args.installed_addons, args.replay)
    if failures:
        parser.exit(1, "Panel provider review needed:\n  " + "\n  ".join(failures) + "\n")


if __name__ == "__main__":
    main()

