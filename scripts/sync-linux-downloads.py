"""Promote one reviewed, published GitHub release to the Linux download branch."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import time

from importlib.util import module_from_spec, spec_from_file_location

ROOT = Path(__file__).resolve().parents[1]
REPO = "N4UX-GIT/Offhand-DualMonitor"
BRANCH = "linux-downloads"
CHECK = "Verified Linux release assets"
BUILD = Path("Companion/Linux/Build")
APPROVAL = Path("Release/Linux/approved.txt")
spec = spec_from_file_location("stage", ROOT / "scripts/stage-linux-companion.py")
stage = module_from_spec(spec)
spec.loader.exec_module(stage)


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT, text=True).strip()


def api(path, data=None, method="POST"):
    args = ["gh", "api", f"repos/{REPO}/{path}"]
    if data is not None:
        args.extend(["--method", method, "--input", "-"])
    result = subprocess.run(args, input=json.dumps(data) if data is not None else None,
                            text=True, capture_output=True)
    if result.returncode:
        print(result.stderr.strip(), file=sys.stderr)
        result.check_returncode()
    return json.loads(result.stdout)


def approved(root):
    version = (root / APPROVAL).read_text(encoding="ascii").strip()
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+(?:-beta\.[0-9]+)?", version):
        raise ValueError("Invalid approved Linux version")
    pin = root / "Release/Linux" / f"v{version}" / stage.SUMS
    expected = stage.manifest(pin)
    expected[stage.SUMS] = hashlib.sha256(pin.read_bytes()).hexdigest()
    directory = root / BUILD
    if {p.name for p in directory.iterdir()} != expected.keys():
        raise ValueError("Build must contain only the five packages and checksum file")
    for name, digest in expected.items():
        path = directory / name
        if path.is_symlink() or not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError(f"Unreviewed Build file {name}")
    return f"linux-companion-v{version}", expected


def verify_release(tag, expected, release):
    # A prerelease is eligible only when explicitly selected by the approved file.
    if release.get("tag_name") != tag or release.get("draft") is not False or not release.get("published_at"):
        raise ValueError("Expected the public release for the approved Linux tag")
    assets = release["assets"]
    if len(assets) != len(expected) or {a["name"] for a in assets} != expected.keys():
        raise ValueError("Unexpected Linux release asset set")
    for asset in assets:
        name = asset["name"]
        if (asset.get("state") != "uploaded" or asset.get("size", 0) <= 0
                or asset.get("digest") != "sha256:" + expected[name]
                or asset.get("browser_download_url") != f"{stage.DOWNLOADS}/{tag}/{name}"):
            raise ValueError(f"Unverified release asset {name}")


def advance(commit, main):
    # Checks and branch rules are eventually consistent. Only retry the same
    # verified commit when GitHub is still waiting for this specific check.
    for delay in (3, 5, 10, 20, 40):
        time.sleep(delay)
        if api("git/ref/heads/main")["object"]["sha"] != main:
            raise ValueError("Approval checkout is stale. Rerun against current main.")
        try:
            updated = api(f"git/refs/heads/{BRANCH}", {"sha": commit, "force": False}, "PATCH")
        except subprocess.CalledProcessError as exc:
            error = (exc.stderr or "") + (exc.stdout or "")
            if CHECK not in error or "is expected" not in error:
                raise
            print("Waiting for GitHub to register the verification check")
            continue
        if updated["object"]["sha"] != commit:
            raise ValueError("Unexpected download branch revision")
        return
    raise ValueError("GitHub did not register the verification check in time")


def promote(tag, tree, main):
    ref = f"heads/{BRANCH}"
    previous = api(f"git/ref/{ref}")["object"]["sha"]
    current = api(f"git/commits/{previous}")
    release_url = f"https://github.com/{REPO}/releases/tag/{tag}"
    readme = (f"# Offhand Linux Companion {tag.removeprefix('linux-companion-v')}\n\n"
              f"[Release notes and original packages]({release_url}) · "
              f"[SHA-256 checksums]({stage.SUMS}) · "
              f"[Installation guide](https://github.com/{REPO}/tree/main/Companion/Linux#install)\n")
    # Reuse the reviewed Git blobs. No installer or release-provided code runs.
    target = api("git/trees", {"base_tree": tree, "tree": [
        {"path": "README.md", "mode": "100644", "type": "blob", "content": readme}
    ]})["sha"]
    if target == current["tree"]["sha"]:
        print(f"{BRANCH} already serves {tag}")
        return
    commit = api("git/commits", {"tree": target, "parents": [previous],
                                "message": f"Publish {tag} verified against {main}"})["sha"]
    api("check-runs", {"name": CHECK, "head_sha": commit, "status": "completed",
                       "conclusion": "success", "details_url": release_url,
                       "output": {"title": tag, "summary": f"Six SHA-256 digests match {main}."}})
    # The non-forced, single ref update cannot replace a competing promotion.
    advance(commit, main)
    print(f"Published {tag} at {commit}")


def sync(publish, event_tag=None, allow_pending=False):
    tag, expected = approved(ROOT)
    if event_tag and event_tag != tag:
        print(f"Ignoring event for a tag other than {tag}")
        return
    try:
        release = api(f"releases/tags/{tag}")
    except subprocess.CalledProcessError as exc:
        if allow_pending and '"status":"404"' in (exc.stdout or "").replace(" ", ""):
            print(f"Waiting for publication of {tag}")
            return
        raise
    if allow_pending and release.get("draft"):
        print(f"Waiting for publication of {tag}")
        return
    verify_release(tag, expected, release)
    print(f"Verified all six published assets for {tag}")
    if publish:
        # The API tree must contain exactly the bytes validated in this checkout.
        tree = git("rev-parse", f"HEAD:{BUILD.as_posix()}")
        entries = api(f"git/trees/{tree}")["tree"]
        blobs = {e["path"]: e["sha"] for e in entries if e["mode"] == "100644"}
        if len(entries) != len(expected) or blobs != {
                name: git("hash-object", "--no-filters", str(BUILD / name)) for name in expected}:
            raise ValueError("Build tree differs from the checked files")
        promote(tag, tree, git("rev-parse", "HEAD"))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--publish", action="store_true")
    args = parser.parse_args()
    try:
        sync(args.publish, os.getenv("RELEASE_TAG"), os.getenv("GITHUB_EVENT_NAME") in {"push", "schedule"})
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as exc:
        sys.exit(f"Linux download verification failed. {exc}")
