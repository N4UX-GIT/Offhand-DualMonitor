"""Restore historical release inputs under ignored dist/, using tracked receipts."""
import argparse
import hashlib
import json
from pathlib import Path
from tempfile import NamedTemporaryFile
from urllib.request import urlopen


ROOT = Path(__file__).resolve().parents[1]
RELEASES = "https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/download"
BETA29_FILES = "https://edge.forgecdn.net/files/9545/550"  # CurseForge file 9545550
VERSIONS = ("2.1.3", "2.1.5", "2.1.5-beta.29", "2.1.5-beta.30")


def write_atomic(path, data):
    with NamedTemporaryFile(dir=path.parent, delete=False) as temp:
        temporary = Path(temp.name)
    try:
        temporary.write_bytes(data)
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def restore(version, root=ROOT):
    if version not in VERSIONS:
        raise ValueError(f"Unknown historical release: {version}")
    addon = version in ("2.1.5-beta.29", "2.1.5-beta.30")
    folder = "Release" if addon else "Companion"
    receipt_name = "addon.json" if addon else "release.json"
    receipt_bytes = (root / folder / "Prepared" / version / receipt_name).read_bytes()
    receipt = json.loads(receipt_bytes.decode("utf-8-sig"))
    if receipt["version"] != version:
        raise ValueError(f"Receipt version differs from {version}")
    if addon:
        assets = {f"Offhand-v{version}.zip": receipt["archiveSha256"]}
    else:
        assets = {f"Offhand-Companion-v{version}.zip": receipt["archiveSha256"],
                  "Offhand.exe": receipt["binarySha256"]}

    cache = root / "dist" / "published-assets" / version
    cache.mkdir(parents=True, exist_ok=True)
    source = BETA29_FILES if version == "2.1.5-beta.29" else f"{RELEASES}/v{version}"
    for name, expected in assets.items():
        path = cache / name
        if path.exists() and hashlib.sha256(path.read_bytes()).hexdigest() == expected.lower():
            continue
        with urlopen(f"{source}/{name}", timeout=60) as response:
            data = response.read()
        if hashlib.sha256(data).hexdigest() != expected.lower():
            raise ValueError(f"Published SHA-256 differs from the receipt for v{version}/{name}")
        write_atomic(path, data)
    receipt_path = cache / receipt_name
    if not receipt_path.exists() or receipt_path.read_bytes() != receipt_bytes:
        write_atomic(receipt_path, receipt_bytes)
    return cache


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", choices=VERSIONS)
    print(restore(parser.parse_args().version))
