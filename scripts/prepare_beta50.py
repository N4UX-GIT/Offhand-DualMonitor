"""Prepare the reviewed Offhand pair locally or check an existing GitHub draft. No writes to GitHub."""

import argparse
import hashlib
import io
import json
from pathlib import Path
import runpy
import subprocess
import sys
import zipfile


ROOT = Path(__file__).resolve().parents[1]
# Last pre-merge revision includes both live receipts and the final bundle notes.
SOURCE = "5d0c0c60d2f8035c7bce194f295eb8e043a2fc88"
ADDON = "v2.1.5-beta.50"
COMPANION = "v2.1.9-beta.7"
ADDON_ZIP = f"Offhand-{ADDON}.zip"
BUNDLE = f"Offhand-Complete-{ADDON}.zip"
PORTABLE = f"Offhand-Companion-{COMPANION}.zip"
EXE = "Offhand.exe"
HASHES = {
    ADDON_ZIP: "c7a755d8a17e1c278794f54091725308649f313a00f94dbd77f946f457236580",
    BUNDLE: "009656b631921861bcb88a1b442c1e879f35f96246f9ff8a19aa8abdd10f3af3",
    PORTABLE: "cdf8169702ba206e3b2701faa7c4ae1dab23edcbbdf43d2a4e70d65c7ff6b8ef",
    EXE: "26a1ba8c49717ef2e9591a1ef1af57b716fb1656f97aae4f0fcb55f340643614",
}
FILES = {ADDON: (ADDON_ZIP, BUNDLE), COMPANION: (PORTABLE, EXE)}
CHECKSUMS = {ADDON: "checksums-sha256.txt", COMPANION: f"checksums-companion-{COMPANION}-sha256.txt"}
REPORT = f"addon-verification-{ADDON}.json"
VERIFIER = runpy.run_path(str(ROOT / "scripts/verify-addon-archive.py"))
REPO = "N4UX-GIT/Offhand-DualMonitor"


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def check_source(tag, require_tag=False):
    ref = f"refs/tags/{tag}"
    if git("tag", "--list", tag).strip():
        if git("rev-parse", ref + "^{commit}").decode().strip() != SOURCE:
            raise ValueError(f"{tag} points to a different revision")
    elif require_tag:
        raise ValueError(f"Missing reviewed tag {tag}")
    # The contributor map is the sole packaged documentation change on main.
    base = VERIFIER["addon_files"](ROOT, SOURCE)
    current = VERIFIER["addon_files"](ROOT, "HEAD")
    changed = {n for n in base.keys() | current.keys() if base.get(n) != current.get(n)}
    if current.get("README.md") == "ceee91822b2c3ce4449e55b980834e12bb0740e1":
        changed.discard("README.md")
    if changed:
        raise ValueError(f"Addon sources have diverged: {sorted(changed)}")
    if git("diff", "--name-only", SOURCE, "HEAD", "--", "Companion/Source", "RELEASE_NOTES.md",
           "Companion/PORTABLE-README.txt", "Companion/Linux.md", "SECURITY.md", "package.ps1"):
        raise ValueError("Companion, packager or bundle sources have diverged")
    for scope in ("backpack-release", "workspace-restart"):
        for revision in (SOURCE, "HEAD"):
            receipt = json.loads(git("show", f"{revision}:tests/compatibility/forever-{scope}.json"))
            if receipt["package_sha256"] != HASHES[ADDON_ZIP] or receipt["companion_sha256"] != HASHES[EXE]:
                raise ValueError(f"Unmatched {scope} receipt at {revision}")
    print(f"{tag} reviewed source {SOURCE}")
    for name in FILES[tag]:
        print(f"{HASHES[name]}  {name}")


def metadata(tag):
    sums = "".join(f"{HASHES[n]}  {n}\n" for n in FILES[tag])
    result = {CHECKSUMS[tag]: sums.encode()}
    if tag == ADDON:
        report = dict(revision=SOURCE, archive=ADDON_ZIP, sha256=HASHES[ADDON_ZIP], files=278)
        result[REPORT] = (json.dumps(report, indent=2) + "\n").encode()
    return result


def notes(tag):
    path = "RELEASE_NOTES.md" if tag == ADDON else "docs/COMPANION-BETA7-NOTES.md"
    body = (ROOT / path).read_text(encoding="utf-8-sig").strip()
    if tag == ADDON:
        body += f"\n\n[Download Windows Companion Beta 7 separately](https://github.com/{REPO}/releases/tag/{COMPANION})."
    return f"{body}\n\n<!-- offhand-companion-version: {COMPANION[1:]} -->\n"


def verify_payload(tag, data):
    for name in FILES[tag]:
        if hashlib.sha256(data[name]).hexdigest() != HASHES[name]:
            raise ValueError(f"Unreviewed bytes for {name}")
    if tag == ADDON:
        with zipfile.ZipFile(io.BytesIO(data[ADDON_ZIP])) as addon, zipfile.ZipFile(io.BytesIO(data[BUNDLE])) as bundle:
            if {n for n in bundle.namelist() if n.startswith("Offhand/")} != set(addon.namelist()):
                raise ValueError("Bundle inventory differs from addon")
            if any(bundle.read(n) != addon.read(n) for n in addon.namelist()):
                raise ValueError("Bundle content differs from addon")
            if bundle.read("RELEASE_NOTES.md").replace(b"\r\n", b"\n") != git("show", f"{SOURCE}:RELEASE_NOTES.md").replace(b"\r\n", b"\n"):
                raise ValueError("Bundle notes differ from reviewed source")
            exe = bundle.read(EXE)
    else:
        with zipfile.ZipFile(io.BytesIO(data[PORTABLE])) as portable:
            if sorted(portable.namelist()) != ["LICENSE", EXE, "README.txt"]:
                raise ValueError("Unexpected portable contents")
            exe = portable.read(EXE)
    if hashlib.sha256(exe).hexdigest() != HASHES[EXE]:
        raise ValueError("Different embedded Companion")


def stage(source, output):
    payload = {name: (source / name).read_bytes() for name in HASHES}
    for tag in FILES:
        verify_payload(tag, payload)
    verified = VERIFIER["verify"](ROOT, source / ADDON_ZIP, SOURCE, source / CHECKSUMS[ADDON])
    if verified != json.loads(metadata(ADDON)[REPORT]):
        raise ValueError("Addon verification differs from expected receipt")
    # Fresh output prevents including stale assets, debug builds or an unsigned MSIX.
    output.mkdir(parents=True, exist_ok=False)
    for tag in FILES:
        folder = output / tag
        folder.mkdir()
        for name in FILES[tag]:
            (folder / name).write_bytes(payload[name])
        for name, content in metadata(tag).items():
            (folder / name).write_bytes(content)
        (output / f"{tag}.md").write_bytes(notes(tag).encode())
        print(f"Prepared {folder}")


def verify_draft(tag, draft, download):
    if draft["draft"] is not True or draft["tag_name"] != tag or draft.get("prerelease") is not True:
        raise ValueError("Expected an unpublished prerelease draft for the selected tag")
    assets = draft["assets"]
    expected = metadata(tag)
    if sorted(a["name"] for a in assets) != sorted([*FILES[tag], *expected]):
        raise ValueError("Draft asset list does not match the release")
    if (draft.get("body") or "").strip().replace("\r\n", "\n") != notes(tag).strip():
        raise ValueError("Draft notes differ from the reviewed release notes")
    data = {a["name"]: download(int(a["id"])) for a in assets}
    if any(data[name] != content for name, content in expected.items()):
        raise ValueError("Draft verification or checksums differ")
    verify_payload(tag, data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    local = commands.add_parser("stage")
    local.add_argument("source", type=Path)
    local.add_argument("output", type=Path)
    for mode in ("preflight", "verify-draft"):
        cmd = commands.add_parser(mode)
        cmd.add_argument("tag", choices=FILES)
        if mode == "verify-draft":
            cmd.add_argument("draft_id", type=int)
    args = parser.parse_args()
    if args.mode == "stage":
        for tag in FILES:
            check_source(tag)
        stage(args.source, args.output)
        return
    check_source(args.tag, require_tag=args.mode == "verify-draft")
    if args.mode == "preflight":
        print(notes(args.tag))
        return
    api = ["gh", "api", "--method", "GET"]
    path = f"repos/{REPO}/releases"
    draft = json.loads(subprocess.check_output([*api, f"{path}/{args.draft_id}"]))
    verify_draft(args.tag, draft, lambda asset: subprocess.check_output(
        [*api, f"{path}/assets/{asset}", "-H", "Accept: application/octet-stream"]))
    print(f"Verified draft {args.draft_id} for {args.tag}")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as exc:
        sys.exit(f"Release check failed: {exc}")
