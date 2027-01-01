"""Review installed EllesmereUI sources for Forever without loading or modifying them."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys

BASELINE = Path(__file__).resolve().parents[1] / "docs" / "ellesmere-anchors.json"
# Triage only. A literal anchor can be temporary, conditional or explicitly saved.
# Hash the complete source too, so computed points and resolver edits cannot silently
# pass just because the literal count stayed the same.
POINT = r"""["'](?:CENTER|TOP|BOTTOM)["']"""
CALL = re.compile(
    r"""\b[\w.]+:SetPoint\s*\(\s*["'][A-Z]+["']\s*,\s*(?:_G\.)?UIParent\s*,\s*"""
    + POINT + r"""(?:\s*,[^\n;]{0,120})?""")
DEFAULT = re.compile(r"""\b(?:point|relPoint)\s*=\s*""" + POINT + r"""[^}\n;]{0,120}""")
COMMENTS = re.compile(r"--\[\[.*?\]\]|--[^\n]*", re.S)


def anchors(source):
    code = COMMENTS.sub(lambda m: "\n" * m.group().count("\n"), source)
    for kind, pattern in (("call", CALL), ("default", DEFAULT)):
        for match in pattern.finditer(code):
            yield code.count("\n", 0, match.start()) + 1, kind, " ".join(match.group().split())


def read(path):
    return path.read_text(encoding="utf-8-sig")


def module(folder, show):
    toc = folder / (folder.name + "_Camelot.toc")
    if not toc.exists():
        toc = folder / (folder.name + ".toc")
    manifest = read(toc)
    meta = dict(re.findall(r"^##\s*([\w-]+):[ \t]*(.*)$", manifest, re.M))
    if "camelot" not in re.split(r"[,\s]+", meta.get("AllowLoadGameType", "camelot").lower()):
        return None
    if "16001" not in re.findall(r"\d+", meta.get("Interface", "")):
        return None
    digest = hashlib.sha256(manifest.encode())
    result = {"version": meta["Version"].strip(), "files": 0, "call": 0, "default": 0}
    for line in manifest.splitlines():
        line = line.strip()
        if not line or line.startswith("#") or folder.name == "EllesmereUILocales":
            continue
        gate = re.search(r"\[AllowLoadGameType\s+([^\]]+)\]", line, re.I)
        if gate and "camelot" not in gate[1].lower():
            continue
        path = line.split("[", 1)[0].strip().replace("\\", "/")
        if path.lower().startswith(("libs/", "locales/", "../ellesmereuilocales/")):
            continue
        if not path.lower().endswith(".lua") or not (folder / path).resolve().is_relative_to(folder.resolve()):
            raise ValueError(f"Review manifest entry in {toc.name}: {path}")
        source = read(folder / path)
        digest.update(b"\0" + path.encode() + b"\0" + source.encode())
        result["files"] += 1
        for number, kind, text in anchors(source):
            result[kind] += 1
            if show:
                print(f"{folder.name}/{path}:{number} {kind} {text}")
    result["sha256"] = digest.hexdigest()
    return result


def inventory(root, show=False):
    result = {}
    for folder in sorted(root.glob("EllesmereUI*")):
        if folder.is_dir():
            record = module(folder, show)
            if record:
                result[folder.name] = record
    if "EllesmereUI" not in result:
        raise ValueError("Expected a Forever AddOns directory containing EllesmereUI.")
    return result


def changes(expected, actual):
    for name in sorted(expected.keys() | actual.keys()):
        if name not in actual:
            yield f"Missing from full suite: {name}"
        elif name not in expected:
            yield f"New module: {name}"
        elif expected[name] != actual[name]:
            fields = [key for key, val in actual[name].items() if val != expected[name].get(key)]
            yield f"Review {name} ({', '.join(fields)})"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons", type=Path)
    parser.add_argument("--list", action="store_true", help="Print matching lines for local review")
    parser.add_argument("--snapshot", type=Path, help="Write a NEW candidate inventory outside AddOns")
    args = parser.parse_args()
    try:
        actual = inventory(args.addons, args.list)
        print(f"{len(actual)} modules, {sum(m['files'] for m in actual.values())} Lua files, "
              f"{sum(m['call'] for m in actual.values())} calls, "
              f"{sum(m['default'] for m in actual.values())} point declarations")
        if args.snapshot:
            if args.snapshot.resolve().is_relative_to(args.addons.resolve()):
                raise ValueError("Keep snapshots outside the installed AddOns directory.")
            with args.snapshot.open("x", encoding="utf-8") as out:
                json.dump(actual, out, indent=2, sort_keys=True)
                out.write("\n")
            return 0
        pending = list(changes(json.loads(read(BASELINE)), actual))
        for item in pending:
            print(item)
        return int(bool(pending))
    except (OSError, ValueError, KeyError) as error:
        print(f"Audit incomplete: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
