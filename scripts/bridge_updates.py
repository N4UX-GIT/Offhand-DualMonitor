"""Compare local Forever provider sources without importing or running addon code."""
import argparse
import hashlib
import json
from pathlib import Path
import os
import re
import stat
import sys

BASELINE = Path(__file__).resolve().parents[1] / "docs" / "bridge-sources.json"
# First matching rule wins. Cover every other source in the module too,
# including added files and changes to TOC loading order.
RULES = {
    "Chattynator": [
        ("window and handler", r"^(API/Main|Display/Main)\.lua$"),
        ("profile and lifecycle", r"^Core/(Config|Initialize|Constants|Utilities)\.lua$"),
        ("tabs and messages", r"^Display/")],
    "EllesmereUI": [
        ("unlock and anchors", "Unlock|Anchor"),
        ("wizard and profiles", "Wizard|Migration|Profile|SpecOverrides")],
    "EllesmereUIActionBars": [
        ("placement and capture", r"_(Layout|Setup|Bars|ApplyAll)\.lua$"),
        ("labels and buttons", "Font|Secure|Button|Keybind")],
    "EllesmereUIChat": [("position and restore", "Position|Init")],
    "EllesmereUIUnitFrames": [("layout and lifecycle", "Lifecycle|Layout|Position|Init|Engine")],
    "EllesmereUIForeverEssentials": [("visual defaults", "JunkItems|ActiveForm|Fishing|LootFeed")],
    "EllesmereUIQoL": [("alerts and arrow", "Alert|Waypoint|Durability")],
    "Baganator": [("view and persistence", "View|Backpack|Anchor|Position|Config")],
    "Syndicator": [], "Formwise": [],
    "OpenMap": [("window", r"^(API|Core|Init|Map/(Window|WorldMap))\.lua$")],
    "DefaultUIPlusPlus": [], "DefaultUIPlusPlus_ActionBars": [], "DefaultUIPlusPlus_UnitFrames": [],
    "ElvUI": [("editor and HUD", "Mover|Profile|ActionBar|UnitFrame")],
}
RETEST = {
    "Chattynator": "Gamepad fit, drag/resize, workspace reload and disable",
    "EllesmereUI": "wizard replay, both Mainhand sides, Unlock discard and restore",
    "EllesmereUIChat": "explicit chat anchors, Gamepad and keyboard return",
    "EllesmereUIActionBars": "bar cascade, 4–8, label scaling and custom positions",
    "EllesmereUIUnitFrames": "player/target, profile and side switch",
    "EllesmereUIForeverEssentials": "named defaults, linked/custom widgets and restore",
    "EllesmereUIQoL": "warnings, waypoint and restore",
    "Baganator": "backpack handoff, toggle, close and restart",
    "Syndicator": "Baganator load order and view handoff",
    "Formwise": "resize and font ownership",
    "OpenMap": "reviewed OpenMap replays and workspace restart",
    "ElvUI": "editor ownership and resize",
}
VERSION = re.compile(rb"(?im)^##[ \t]*Version[ \t]*:[ \t]*([^\n]*)$")


BRIDGES = BASELINE.parents[1] / "Bridges"
# Include literal aliases used by adapters as well as the folder convention.
# Non-literal vendor names must be declared below. No vendor Lua is evaluated.
ALIASES = {"BigWigs": ["BigWigs_Plugins"], "Auctioneer": ["BeanCounter", "SlideBar"],
           "Leatrix": ["Leatrix_Plus", "Leatrix_Maps"], "DoesItDiePlus": ["DoesItDie"]}
LITERAL = re.compile(r'\b(?:loaded\s*=\s*|(?:Shared\.(?:Available|IsLoaded)|IsAddOnLoaded|GetAddOnMetadata|RegisterAddonData|RegisterBridge)\s*\(\s*)["\x27]([!\w.-]+)["\x27]')
LISTS = re.compile(r'(?:Shared\.(?:Start|Register)\([^()\n]*,\s*|(?:\baddons|\bMODULES)\s*=\s*)\{([^{}]+)\}')

def catalog(bridges=BRIDGES):
    owners = {}
    for folder in sorted(bridges.iterdir()):
        if not folder.is_dir() or folder.name == "Shared":
            continue
        owner = folder.name
        names = {owner, *ALIASES.get(owner, [])}
        for path in folder.rglob("*.lua"):
            text = path.read_text(encoding="utf-8-sig")
            names.update(LITERAL.findall(text))
            for group in LISTS.findall(text):
                names.update(re.findall(r'["\x27]([!\w.-]+)["\x27]', group))
        for name in names:
            owners.setdefault(name.casefold(), set()).add(owner)
    for name in RULES:
        owners.setdefault(name.casefold(), set()).add(name)
    return owners

def family(name, owners):
    key = name.casefold()
    if key in owners:
        return owners[key]
    # A suite can ship new modules without changing any existing bridge file.
    for prefix, owner in (("ellesmereui", "EllesmereUI"), ("auc-", "Auctioneer"),
                          ("dungeonsforever", "DungeonsForever"), ("grid2", "Grid2"),
                          ("enchantrix-", "Auctioneer"), ("questiedb", "Questie")):
        if key.startswith(prefix):
            return {owner}
    return owners.get(key.partition("_")[0], set())

def primary(folder):
    tocs = {p.name.casefold(): p for p in folder.iterdir() if p.suffix.lower() == ".toc" and p.is_file()}
    for suffix in ("_Camelot.toc", "-Camelot.toc", "_Forever.toc", "-Forever.toc", ".toc"):
        path = tocs.get((folder.name + suffix).casefold())
        if path:
            return path
    return next(iter(tocs.values())) if len(tocs) == 1 else None

def sources(folder):
    # Reject junctions before descent. Avoid resolving every path component
    # again for every individual file in large suites.
    with os.scandir(folder) as entries:
        for entry in entries:
            attrs = entry.stat(follow_symlinks=False)
            if entry.is_symlink() or getattr(attrs, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
                raise ValueError(f"Linked source in {folder.name}")
            if entry.is_dir(follow_symlinks=False):
                yield from sources(Path(entry.path))
            elif entry.is_file(follow_symlinks=False):
                yield Path(entry.path)


def fingerprint(folder):
    groups = {}
    version = None
    toc = primary(folder)
    for path in sources(folder):
        suffix = path.suffix.lower()
        if suffix not in (".lua", ".xml", ".toc"):
            continue
        name = path.relative_to(folder).as_posix()
        source = path.read_bytes().removeprefix(b"\xef\xbb\xbf").replace(b"\r\n", b"\n").replace(b"\r", b"\n")
        if path == toc:
            fields = VERSION.findall(source)
            if not fields and folder.name in ("OpenXP_Nav", "TellMeWhen_Options"):
                version = "(unversioned)"
            if len(fields) == 1:
                version = fields[0].decode("utf-8").strip()
                source = VERSION.sub(b"## Version:", source)
        group = next((label for label, pattern in RULES.get(folder.name, ()) if re.search(pattern, name, re.I)), "other sources")
        if suffix == ".toc":
            group = "manifests"
        # Include the path so additions, renames and removals are observable.
        groups.setdefault(group, []).append(name.encode() + b"\0" + hashlib.sha256(source).digest())
    return {"version": version, "groups": {
        key: hashlib.sha256(b"".join(sorted(values))).hexdigest() for key, values in groups.items()}}


def inventory(root):
    if not root.is_dir():
        raise ValueError("Expected a Forever AddOns folder")
    owners = catalog()
    modules = {}
    for folder in sorted(root.iterdir()):
        if not folder.is_dir() or not family(folder.name, owners):
            continue
        if folder.resolve().parent != root.resolve():
            raise ValueError(f"External addon directory: {folder.name}")
        key = next((n for n in RULES if n.casefold() == folder.name.casefold()), folder.name)
        modules[key] = fingerprint(folder)
    return modules


def changes(expected, current):
    owners = catalog()
    for name, new in sorted(current.items()):
        old = expected.get(name, {})
        before, after = old.get("groups", {}), new["groups"]
        groups = sorted(k for k in before.keys() | after.keys() if before.get(k) != after.get(k))
        reasons = []
        if not new["version"]:
            reasons.append("missing or ambiguous version")
        if not old:
            reasons.append("new provider")
        elif groups:
            reasons.append("source")
        elif old.get("version") != new["version"]:
            reasons.append("metadata only")
        suite = next((s for s in ("EllesmereUI", "DefaultUIPlusPlus") if name != s and name.startswith(s)), None)
        if suite and (suite not in current or current[suite]["version"] != new["version"]):
            reasons.append("missing or mismatched core")
        if name == "Baganator" and "Syndicator" not in current:
            reasons.append("missing Syndicator")
        if reasons:
            yield {"module": name, "from": old.get("version"), "to": new["version"], "reasons": reasons,
                   "groups": groups, "retest": RETEST.get(name, " / ".join(sorted(family(name, owners))) + " load, custom placement, replacement and release")}


def compare(root, baseline=BASELINE):
    expected = json.loads(baseline.read_text(encoding="utf-8"))
    if baseline == BASELINE:
        # Local change detectors, not version approvals. Never shadow a reviewed entry.
        observed = BASELINE.with_name("bridge-observations.json")
        if observed.is_file():
            expected = {**json.loads(observed.read_text(encoding="utf-8")), **expected}
    current = inventory(root)
    owners = catalog()
    targets = set(expected) | {n for v in owners.values() for n in v}
    return {"checked": sorted(current), "absent": sorted(targets - current.keys()),
            "integration_folders": len([d for d in BRIDGES.iterdir() if d.is_dir() and d.name != "Shared"]),
            "review": list(changes(expected, current))}


def display(result):
    print(f"Bridge inventory: {result['integration_folders']} integration folders")
    print(f"Forever provider sources: {len(result['checked'])} installed, {len(result['review'])} need review")
    for row in result["review"]:
        print(f"  {row['module']} {row['from']} -> {row['to']} ({', '.join(row['reasons'])})")
        if row["groups"]:
            print("    Changed: " + ", ".join(row["groups"]))
        print("    Retest: " + row["retest"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons", type=Path)
    parser.add_argument("--baseline", type=Path, default=BASELINE)
    parser.add_argument("--snapshot", type=Path, help="Create a new comparison file outside AddOns")
    parser.add_argument("--strict", action="store_true", help="Fail on changes or an empty scan")
    args = parser.parse_args()
    if args.snapshot and args.strict:
        parser.error("Snapshot creation cannot certify a comparison")
    try:
        if args.snapshot:
            if args.snapshot.resolve().is_relative_to(args.addons.resolve()):
                raise ValueError("Keep snapshots outside AddOns")
            data = inventory(args.addons)
            if not data or any(not module["version"] for module in data.values()):
                raise ValueError("No supported modules or incomplete provider metadata")
            with args.snapshot.open("x", encoding="utf-8", newline="\n") as out:
                json.dump(data, out, indent=2, sort_keys=True)
                out.write("\n")
            return 0
        result = compare(args.addons, args.baseline)
        display(result)
        return int(args.strict and (not result["checked"] or bool(result["review"])))
    except (OSError, ValueError) as error:
        print(f"Scan incomplete: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
