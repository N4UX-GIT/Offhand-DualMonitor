"""Stage a reviewed addon and Complete bundle or verify an unpublished GitHub draft."""

import argparse
import hashlib
import io
import json
from pathlib import Path
import subprocess
import sys
import zipfile

from prepare_beta50 import EXE, REPO, ROOT, VERIFIER, git

CHECKSUMS = "checksums-sha256.txt"


class ReviewedRelease:
    def check_tag(self, require_tag):
        if git("tag", "--list", self.tag).strip():
            if git("rev-parse", f"refs/tags/{self.tag}^{{commit}}").decode().strip() != self.source:
                raise ValueError("Wrong tag target")
        elif require_tag:
            raise ValueError("Missing reviewed tag")

    def verify_draft(self, draft, download):
        expected = self.metadata()
        if (draft["draft"] is not True or draft["prerelease"] is not True or draft["tag_name"] != self.tag
                or (draft.get("body") or "").replace("\r\n", "\n").strip() != self.notes().strip()
                or sorted(a["name"] for a in draft["assets"]) != sorted([*self.hashes, *expected])):
            raise ValueError("Unexpected draft, release notes or asset list")
        data = {a["name"]: download(int(a["id"])) for a in draft["assets"]}
        if any(data[name] != value for name, value in expected.items()):
            raise ValueError("Draft verification report or checksums differ")
        self.verify_payload(data)


class ReviewedAddon(ReviewedRelease):
    def __init__(self, beta, source, addon, complete, companion, executable, live_exe=None, *, file_count=296):
        self.beta = beta
        self.file_count = file_count
        self.source = source
        self.tag = f"v2.1.5-beta.{beta}"
        self.addon = f"Offhand-{self.tag}.zip"
        self.complete = f"Offhand-Complete-{self.tag}.zip"
        self.hashes = {self.addon: addon, self.complete: complete}
        self.companion = companion
        self.executable = executable
        self.live_exe = live_exe or executable
        self.report = f"addon-verification-{self.tag}.json"

    def check_source(self, require_tag=False):
        self.check_tag(require_tag)
        if VERIFIER["addon_files"](ROOT, self.source) != VERIFIER["addon_files"](ROOT, "HEAD"):
            raise ValueError("Addon changed since review")
        if git("diff", "--name-only", self.source, "HEAD", "--", "Companion", "RELEASE_NOTES.md",
               "SECURITY.md", "package.ps1", f"docs/CURSEFORGE-BETA{self.beta}-NOTES.md"):
            raise ValueError("Release inputs changed since review")
        for case in ("backpack-release", "workspace-restart"):
            path = f"tests/compatibility/forever-{case}.json"
            receipt = json.loads(git("show", f"{self.source}:{path}"))
            if (receipt["package_sha256"] != self.hashes[self.addon] or receipt["companion_sha256"] != self.live_exe
                    or git("diff", "--name-only", self.source, "HEAD", "--", path)):
                raise ValueError(f"Check live evidence for {case}")
        print(f"Reviewed {self.tag} at {self.source}")

    def notes(self):
        body = git("show", f"{self.source}:RELEASE_NOTES.md").decode("utf-8-sig").strip()
        return body + f"\n\n<!-- offhand-companion-version: {self.companion} -->\n"

    def metadata(self):
        report = dict(revision=self.source, archive=self.addon, sha256=self.hashes[self.addon], files=self.file_count)
        return {
            CHECKSUMS: "".join(f"{v}  {k}\n" for k, v in self.hashes.items()).encode(),
            self.report: (json.dumps(report, indent=2) + "\n").encode(),
        }

    def verify_payload(self, data):
        for name, expected in self.hashes.items():
            if hashlib.sha256(data[name]).hexdigest() != expected:
                raise ValueError(f"Unexpected archive bytes for {name}")
        with (zipfile.ZipFile(io.BytesIO(data[self.addon])) as addon,
              zipfile.ZipFile(io.BytesIO(data[self.complete])) as bundle):
            extras = ["Companion/LICENSE", "Companion/Linux.md", "Companion/README.txt",
                      EXE, "README.md", "RELEASE_NOTES.md", "SECURITY.md"]
            if sorted(bundle.namelist()) != sorted(addon.namelist() + extras):
                raise ValueError("Unexpected bundle contents")
            if any(bundle.read(n) != addon.read(n) for n in addon.namelist()):
                raise ValueError("Different addon inside bundle")
            if hashlib.sha256(bundle.read(EXE)).hexdigest() != self.executable:
                raise ValueError(f"Expected published Companion {self.companion}")
            notes = git("show", f"{self.source}:RELEASE_NOTES.md")
            if bundle.read("RELEASE_NOTES.md").replace(b"\r\n", b"\n") != notes.replace(b"\r\n", b"\n"):
                raise ValueError("Different bundle notes")

    def stage(self, source, output):
        payload = {name: (source / name).read_bytes() for name in self.hashes}
        self.verify_payload(payload)
        report = VERIFIER["verify"](ROOT, source / self.addon, self.source, source / CHECKSUMS)
        if report != json.loads(self.metadata()[self.report]):
            raise ValueError("Archive verification mismatch")
        output.mkdir(parents=True, exist_ok=False)
        folder = output / self.tag
        folder.mkdir()
        for name, content in {**payload, **self.metadata()}.items():
            (folder / name).write_bytes(content)
        (output / f"{self.tag}.md").write_bytes(self.notes().encode())
        print(f"Prepared {folder}")

    def main(self, paired=None):
        sys.stdout.reconfigure(encoding="utf-8")
        releases = {self.tag: self}
        if paired:
            releases[paired.tag] = paired
        parser = argparse.ArgumentParser(description=__doc__)
        commands = parser.add_subparsers(dest="mode", required=True)
        local = commands.add_parser("stage")
        local.add_argument("source", type=Path)
        local.add_argument("output", type=Path)
        commands.add_parser("preflight").add_argument("tag", choices=releases)
        draft = commands.add_parser("verify-draft")
        draft.add_argument("tag", choices=releases)
        draft.add_argument("draft_id", type=int)
        args = parser.parse_args()
        # A paired release checks both sources before staging either folder.
        selected = (paired or self) if args.mode == "stage" else releases[args.tag]
        selected.check_source(require_tag=args.mode == "verify-draft")
        if args.mode == "stage":
            if paired:
                assets, notes = paired.prepare(args.source)
            self.stage(args.source, args.output)
            if paired:
                folder = args.output / paired.tag
                folder.mkdir()
                for name, content in assets.items():
                    (folder / name).write_bytes(content)
                (args.output / f"{paired.tag}.md").write_bytes(notes.encode())
                print(f"Prepared {folder}")
        elif args.mode == "preflight":
            print(selected.notes())
        else:
            api = ["gh", "api", "--method", "GET"]
            path = f"repos/{REPO}/releases"
            info = json.loads(subprocess.check_output([*api, f"{path}/{args.draft_id}"]))
            selected.verify_draft(info, lambda asset: subprocess.check_output(
                [*api, f"{path}/assets/{asset}", "-H", "Accept: application/octet-stream"]))
            print(f"Verified draft {args.draft_id}")
