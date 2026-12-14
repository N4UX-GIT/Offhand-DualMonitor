"""Prepare a Linux source handoff. Only the final job can write to linux/develop."""
import argparse
import base64
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "Companion/Linux/"
VERSION = SOURCE + "offhand_companion/__init__.py"
ARCH = SOURCE + "packaging/arch/PKGBUILD"
APPROVAL = "Release/Linux/approved.txt"
BRANCH = "linux/develop"
REPO = "N4UX-GIT/Offhand-DualMonitor"
spec = importlib.util.spec_from_file_location("handoff", ROOT / "scripts/stage-linux-companion.py")
handoff = importlib.util.module_from_spec(spec)
spec.loader.exec_module(handoff)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def read(commit, path):
    return git("show", f"{commit}:{path}")


def number(version):
    if not re.fullmatch(r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)", version):
        raise ValueError("Expected a Linux package version like 0.9.1")
    return tuple(map(int, version.split(".")))


def next_version(current, requested):
    major, minor, patch = number(current)
    if number(requested) < number(current):
        raise ValueError("Sync linux/develop with main before preparing a release")
    return f"{major}.{minor}.{patch + 1}" if requested == current else requested


def source_version(data):
    versions = re.findall(rb'^__version__ = "([^"]+)"$', data, re.M)
    if len(versions) != 1:
        raise ValueError("Expected one __version__ assignment")
    return versions[0].decode("ascii")


def version_files(commit, version):
    number(version)
    init = read(commit, VERSION)
    old = source_version(init)
    number(old)
    pkg, count = re.subn(rb"^pkgver=.*$", b"pkgver=" + version.encode(), read(commit, ARCH), flags=re.M)
    if count != 1:
        raise ValueError("Expected one Arch pkgver")
    return {VERSION: init.replace(f'__version__ = "{old}"'.encode(), f'__version__ = "{version}"'.encode()),
            ARCH: pkg}


def fingerprint(commit, overrides=None):
    """Hash inputs including executable bits, independent of the candidate commit ID."""
    digest = hashlib.sha256()
    for row in git("ls-tree", "-rz", commit, "--", SOURCE).split(b"\0"):
        if not row:
            continue
        meta, name = row.split(b"\t", 1)
        path = name.decode()
        relative = path[len(SOURCE):]
        if relative.startswith(("Build/", "tests/")) or relative in (".gitignore", "CHANGELOG.md"):
            continue
        mode, kind, oid = meta.split()
        if kind != b"blob" or mode not in (b"100644", b"100755"):
            raise ValueError(f"Expected regular package input: {path}")
        if overrides and path in overrides:
            data = overrides[path]
            oid = hashlib.sha1(b"blob %d\0" % len(data) + data).hexdigest().encode()
        digest.update(mode + b" " + oid + b"\t" + name + b"\0")
    return digest.hexdigest()


def plan(base, head, rehearsal=False):
    current = read(base, APPROVAL).decode().strip()
    if not rehearsal and fingerprint(base) == fingerprint(head):
        return None
    version = next_version(current, source_version(read(head, VERSION)))
    if git("ls-tree", base, "--", f"Release/Linux/v{version}"):
        raise ValueError("Never replace an already reviewed version")
    return version


def prepare(commit, version, packages):
    files = list(packages.iterdir())
    if ({p.name for p in files} != handoff.PACKAGES or
            any(p.is_symlink() or not p.is_file() or not 0 < p.stat().st_size <= 10_000_000 for p in files)):
        raise ValueError("Expected five non-empty, regular Linux packages")
    updates = version_files(commit, version)
    pin = f"Release/Linux/v{version}/"
    updates[pin + "source.sha256"] = (fingerprint(commit, updates) + "\n").encode()
    sums = []
    for name in sorted(handoff.PACKAGES):
        data = (packages / name).read_bytes()
        updates[SOURCE + "Build/" + name] = data
        sums.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
    manifest = "".join(sums).encode()
    updates[SOURCE + "Build/" + handoff.SUMS] = updates[pin + handoff.SUMS] = manifest
    updates[APPROVAL] = (version + "\n").encode()
    return {name: data for name, data in updates.items()
            if not git("ls-tree", commit, "--", name) or read(commit, name) != data}


def check(base, head):
    proposed = read(head, APPROVAL).decode().strip()
    if fingerprint(base) == fingerprint(head) and read(base, APPROVAL) == read(head, APPROVAL):
        if git("diff", "--name-only", base, head, "--", SOURCE + "Build", "Release/Linux/v*"):
            raise ValueError("Do not change reviewed packages without a new Linux source version")
        return
    version = plan(base, head)
    if proposed != version or version != source_version(read(head, VERSION)):
        raise ValueError("Wait for Linux packaging to commit the candidate before merging")
    pin = f"Release/Linux/v{version}/"
    changed = git("diff", "--name-only", "--no-renames", base, head, "--", "Release/Linux/v*")
    if set(changed.decode().splitlines()) != {pin + handoff.SUMS, pin + "source.sha256"}:
        raise ValueError("Review exactly one new Linux manifest and preserve older versions")
    if (not git("ls-tree", head, "--", pin + "source.sha256") or
            read(head, pin + "source.sha256").decode().strip() != fingerprint(head)):
        raise ValueError("Missing or stale Linux build. Wait for the latest source handoff.")


def commit_changes(head, version, updates):
    if not updates:
        print("No changes to commit")
        return
    # The server compares the exact source head and commits every file atomically.
    query = """mutation($input: CreateCommitOnBranchInput!) {
      createCommitOnBranch(input: $input) { commit { oid url } }
    }"""
    payload = {"query": query, "variables": {"input": {
        "branch": {"repositoryNameWithOwner": REPO, "branchName": BRANCH},
        "expectedHeadOid": head,
        "message": {"headline": f"Prepare Linux Companion {version} for review",
                    "body": f"Source {head}\nBuild {os.environ['GITHUB_RUN_ID']}"},
        "fileChanges": {"additions": [
            {"path": path, "contents": base64.b64encode(data).decode()} for path, data in updates.items()
        ]},
    }}}
    result = subprocess.check_output(["gh", "api", "graphql", "--input", "-"],
                                     input=json.dumps(payload).encode())
    print(json.loads(result)["data"]["createCommitOnBranch"]["commit"]["url"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["plan", "stamp", "assemble", "check"])
    parser.add_argument("--base", default="origin/main")
    parser.add_argument("--head", default="HEAD")
    parser.add_argument("--rehearse", action="store_true")
    parser.add_argument("--packages", type=Path)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    if args.action == "check":
        check(args.base, args.head)
        return
    if args.action == "stamp":
        for path, data in version_files("HEAD", os.environ["VERSION"]).items():
            (ROOT / path).write_bytes(data)
        return
    version = plan(args.base, args.head, args.rehearse)
    if args.action == "plan":
        print(version or "")
        return
    if not version or version != os.environ["VERSION"]:
        raise ValueError("The approval base changed during the build. Retry from the latest main.")
    updates = prepare(args.head, version, args.packages)
    for path, data in updates.items():
        print(hashlib.sha256(data).hexdigest(), path)
    if args.write:
        if (args.rehearse or os.environ["GITHUB_REPOSITORY"] != REPO
                or os.environ["GITHUB_REF"] != "refs/heads/" + BRANCH
                or args.head != os.environ["GITHUB_SHA"]):
            raise ValueError("Only the source branch at the triggering revision can receive a commit")
        commit_changes(args.head, version, updates)
    else:
        print("Rehearsal only. No commit or release.")


if __name__ == "__main__":
    main()
