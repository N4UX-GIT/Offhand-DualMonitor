"""Stage the Beta 51 addon and Complete bundle or verify an unpublished GitHub draft."""

import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import zipfile

from prepare_beta50 import EXE, HASHES as BETA50_HASHES, REPO, ROOT, VERIFIER, git

SOURCE = "87000e037c8b71de63900a1972cc1cb8c8feae06"
TAG = "v2.1.5-beta.51"
ADDON = f"Offhand-{TAG}.zip"
COMPLETE = f"Offhand-Complete-{TAG}.zip"
HASHES = {
    ADDON: "fec366f43f34b17ab660797dfe703f8a8a36690418e4e5d50f372d589f0b46c0",
    COMPLETE: "fa35961aca4d77d40b22e68e0eb3cefac983d510f1837dfd573f70565f0dff89",
}
# The locally installed copy and the previously published portable build differ.
LIVE_EXE = "6a700241e2306347625ea7dd6ca8220439c7564b1cf862c91fb3ad97799564c7"
CHECKSUMS = "checksums-sha256.txt"
REPORT = f"addon-verification-{TAG}.json"


def check_source(require_tag=False):
    if git("tag", "--list", TAG).strip():
        if git("rev-parse", f"refs/tags/{TAG}^{{commit}}").decode().strip() != SOURCE:
            raise ValueError("Wrong tag target")
    elif require_tag:
        raise ValueError("Missing reviewed tag")
    if VERIFIER["addon_files"](ROOT, SOURCE) != VERIFIER["addon_files"](ROOT, "HEAD"):
        raise ValueError("Addon changed since review")
    if git("diff", "--name-only", SOURCE, "HEAD", "--", "Companion", "RELEASE_NOTES.md",
           "SECURITY.md", "package.ps1", "docs/CURSEFORGE-BETA51-NOTES.md"):
        raise ValueError("Release inputs changed since review")
    for case in ("backpack-release", "workspace-restart"):
        path = f"tests/compatibility/forever-{case}.json"
        receipt = json.loads(git("show", f"{SOURCE}:{path}"))
        if (receipt["package_sha256"] != HASHES[ADDON] or receipt["companion_sha256"] != LIVE_EXE
                or git("diff", "--name-only", SOURCE, "HEAD", "--", path)):
            raise ValueError(f"Check live evidence for {case}")
    print(f"Reviewed {TAG} at {SOURCE}")


def notes():
    body = git("show", f"{SOURCE}:RELEASE_NOTES.md").decode("utf-8-sig").strip()
    return body + "\n\n<!-- offhand-companion-version: 2.1.9-beta.7 -->\n"


def metadata():
    report = dict(revision=SOURCE, archive=ADDON, sha256=HASHES[ADDON], files=296)
    return {
        CHECKSUMS: "".join(f"{v}  {k}\n" for k, v in HASHES.items()).encode(),
        REPORT: (json.dumps(report, indent=2) + "\n").encode(),
    }


def verify_payload(data):
    for name, expected in HASHES.items():
        if hashlib.sha256(data[name]).hexdigest() != expected:
            raise ValueError(f"Unexpected archive bytes for {name}")
    with zipfile.ZipFile(io.BytesIO(data[ADDON])) as addon, zipfile.ZipFile(io.BytesIO(data[COMPLETE])) as bundle:
        extras = ["Companion/LICENSE", "Companion/Linux.md", "Companion/README.txt",
                  EXE, "README.md", "RELEASE_NOTES.md", "SECURITY.md"]
        if sorted(bundle.namelist()) != sorted(addon.namelist() + extras):
            raise ValueError("Unexpected bundle contents")
        if any(bundle.read(n) != addon.read(n) for n in addon.namelist()):
            raise ValueError("Different addon inside bundle")
        if hashlib.sha256(bundle.read(EXE)).hexdigest() != BETA50_HASHES[EXE]:
            raise ValueError("Expected published Companion Beta 7")
        if bundle.read("RELEASE_NOTES.md").replace(b"\r\n", b"\n") != git("show", f"{SOURCE}:RELEASE_NOTES.md").replace(b"\r\n", b"\n"):
            raise ValueError("Different bundle notes")


def stage(source, output):
    payload = {name: (source / name).read_bytes() for name in HASHES}
    verify_payload(payload)
    report = VERIFIER["verify"](ROOT, source / ADDON, SOURCE, source / CHECKSUMS)
    if report != json.loads(metadata()[REPORT]):
        raise ValueError("Archive verification mismatch")
    output.mkdir(parents=True, exist_ok=False)
    folder = output / TAG
    folder.mkdir()
    for name, content in {**payload, **metadata()}.items():
        (folder / name).write_bytes(content)
    (output / f"{TAG}.md").write_bytes(notes().encode())
    print(f"Prepared {folder}")


def verify_draft(draft, download):
    expected = metadata()
    if (draft["draft"] is not True or draft["prerelease"] is not True or draft["tag_name"] != TAG
            or (draft.get("body") or "").replace("\r\n", "\n").strip() != notes().strip()
            or sorted(a["name"] for a in draft["assets"]) != sorted([*HASHES, *expected])):
        raise ValueError("Unexpected draft, release notes or asset list")
    data = {a["name"]: download(int(a["id"])) for a in draft["assets"]}
    if any(data[name] != value for name, value in expected.items()):
        raise ValueError("Draft verification report or checksums differ")
    verify_payload(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="mode", required=True)
    local = commands.add_parser("stage")
    local.add_argument("source", type=Path)
    local.add_argument("output", type=Path)
    commands.add_parser("preflight").add_argument("tag", choices=[TAG])
    draft = commands.add_parser("verify-draft")
    draft.add_argument("tag", choices=[TAG])
    draft.add_argument("draft_id", type=int)
    args = parser.parse_args()
    check_source(require_tag=args.mode == "verify-draft")
    if args.mode == "stage":
        stage(args.source, args.output)
    elif args.mode == "preflight":
        print(notes())
    else:
        api = ["gh", "api", "--method", "GET"]
        path = f"repos/{REPO}/releases"
        info = json.loads(subprocess.check_output([*api, f"{path}/{args.draft_id}"]))
        verify_draft(info, lambda asset: subprocess.check_output(
            [*api, f"{path}/assets/{asset}", "-H", "Accept: application/octet-stream"]))
        print(f"Verified draft {args.draft_id}")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
