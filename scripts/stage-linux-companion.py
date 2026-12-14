"""Stage Linux packages against a reviewed manifest. No install, execution or publication."""
import argparse
import hashlib
from pathlib import Path
import re
import shutil
import tempfile
from urllib.request import urlopen

ROOT = Path(__file__).resolve().parents[1]
DOWNLOADS = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download"
SUMS = "SHA256SUMS.txt"
PACKAGES = {
    "offhand-companion_all.deb",
    "offhand-companion-fedora.noarch.rpm",
    "offhand-companion-opensuse.noarch.rpm",
    "offhand-companion-any.pkg.tar.zst",
    "offhand-companion-per-user.tar.gz",
}


def manifest(path):
    entries = {}
    for line in path.read_text(encoding="ascii").splitlines():
        match = re.fullmatch(r"([0-9a-f]{64})  (.+)", line)
        if not match or match[2] not in PACKAGES or match[2] in entries:
            raise ValueError(f"Invalid or duplicate entry in {path}")
        entries[match[2]] = match[1]
    if set(entries) != PACKAGES:
        raise ValueError(f"Incomplete Linux package list in {path}")
    return entries


def stage(version, source, root=ROOT):
    if not re.fullmatch(r"\d+\.\d+\.\d+(?:-beta\.\d+)?", version, re.ASCII):
        raise ValueError("Use a Linux version such as 0.9.0")
    expected = manifest(root / "Release" / "Linux" / f"v{version}" / SUMS)
    output = root / "dist" / f"linux-companion-v{version}"
    if output.exists():
        raise FileExistsError(f"Preserving existing output at {output}")
    if source is not None:
        files = list(source.iterdir())
        if ({p.name for p in files} != PACKAGES | {SUMS}
                or any(p.is_symlink() or not p.is_file() for p in files)):
            raise ValueError("Expected the five regular Linux packages and SHA256SUMS.txt only")
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        candidate = Path(tmp) / "packages"
        candidate.mkdir()
        for name in [SUMS, *sorted(PACKAGES)]:
            target = candidate / name
            if source is None:
                with urlopen(f"{DOWNLOADS}/linux-companion-v{version}/{name}", timeout=45) as src, target.open("wb") as dst:
                    shutil.copyfileobj(src, dst)
            else:
                shutil.copyfile(source / name, target)
            if name == SUMS:
                if manifest(target) != expected:
                    raise ValueError("Candidate checksums differ from the reviewed manifest")
            elif hashlib.sha256(target.read_bytes()).hexdigest() != expected[name]:
                raise ValueError(f"SHA-256 mismatch for {name}")
        candidate.rename(output)
    return output


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    inputs = parser.add_mutually_exclusive_group(required=True)
    inputs.add_argument("--source", type=Path, help="Directory of extracted review packages")
    inputs.add_argument("--published", action="store_true", help="Download the exact public tester release")
    args = parser.parse_args()
    try:
        print("Verified five packages in", stage(args.version, args.source))
    except (OSError, ValueError) as exc:
        parser.exit(1, f"Linux staging failed. {exc}\n")
