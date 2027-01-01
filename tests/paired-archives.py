"""Check paired downloads after verify-addon-archive.py has verified the standalone addon."""
import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]


def check(directory, addon, companion, exe, candidate=None):
    suffix = f"-{candidate}" if candidate else ""
    game = f"Offhand-v{addon}{suffix}.zip"
    portable = f"Offhand-Companion-v{companion}{suffix}.zip"
    complete = f"Offhand-Complete-v{addon}{suffix}.zip"
    names = [game, portable, complete, "Offhand.exe"]
    hashes = {n: sha256((directory / n).read_bytes()).hexdigest().upper() for n in names}
    recorded = (directory / "checksums-sha256.txt").read_text("utf-8-sig").splitlines()
    if sorted(recorded) != sorted(f"{h}  {n}" for n, h in hashes.items()):
        raise ValueError("Expected four exact checksums for the paired downloads")
    binary = exe.read_bytes()
    if binary != (directory / "Offhand.exe").read_bytes():
        raise ValueError("Wrong standalone executable")
    with (ZipFile(directory / game) as game_zip, ZipFile(directory / portable) as app,
          ZipFile(directory / complete) as bundle):
        docs = ["README.md", "RELEASE_NOTES.md", "SECURITY.md", "Companion/Linux.md"]
        extra = [*docs, "Companion/README.txt", "Companion/LICENSE", "Offhand.exe"]
        if sorted(app.namelist()) != ["LICENSE", "Offhand.exe", "README.txt"]:
            raise ValueError("Unexpected portable contents")
        if sorted(bundle.namelist()) != sorted(game_zip.namelist() + extra):
            raise ValueError("Unexpected Complete contents")
        for path in game_zip.namelist():
            if game_zip.read(path) != bundle.read(path):
                raise ValueError(f"Different addon file in Complete at {path}")
        if app.read("Offhand.exe") != binary or bundle.read("Offhand.exe") != binary:
            raise ValueError("Wrong bundled executable")
        for path in ("LICENSE", "README.txt"):
            if app.read(path) != bundle.read("Companion/" + path):
                raise ValueError(f"Different Companion {path} in Complete")
        label = companion + (f" (private QA {candidate})" if candidate else "")
        readme = app.read("README.txt").decode("utf-8-sig").splitlines()
        if f"Version: {label}" not in readme or f"Offhand.exe SHA-256: {hashes['Offhand.exe']}" not in readme:
            raise ValueError("Wrong Companion version or executable digest in README.txt")
        for path in docs:
            expected = (ROOT / path).read_bytes()
            if candidate and path in ("README.md", "RELEASE_NOTES.md"):
                warning = (f"> Private QA {candidate} | Addon {addon} | Companion {companion}. "
                           "Use the included Offhand.exe. Do not distribute.\n\n")
                expected = warning.encode() + expected
            if bundle.read(path) != expected:
                raise ValueError(f"Incorrect or unlabelled bundle document at {path}")
    print(f"PASS: all four checksums, exact addon and EXE, paired documents and inventories ({complete})")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("addon")
    parser.add_argument("companion")
    parser.add_argument("exe", type=Path)
    parser.add_argument("--candidate-id", dest="candidate")
    check(**vars(parser.parse_args()))
