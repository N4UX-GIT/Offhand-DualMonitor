"""Check the built-in integration conventions and generate a source inventory."""
import argparse
import collections
import hashlib
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
REPORT = Path("docs/BRIDGE-AUDIT.md")
ORDER = ("Core/AddonResilience.lua", "Core/Bridges.lua", "Bridges/Shared/DefaultAnchors.lua")
# Preserve quoted identifiers while dropping comments, including long comments.
TOKEN = re.compile(r"""--\[(=*)\[.*?\]\1\]|--[^\n]*|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\[(=*)\[.*?\]\2\]""", re.S)
WRITE = re.compile(r"[:.]\s*(?:ClearAllPoints|SetPoint|SetAllPoints)\s*[(,]")
REGISTER = r'\b(Shared\.(?:Start|Register)|API\.Register(?:Bridge|AddonData))\s*\(\s*'
GUARD = r'\b(Shared\.NewOwnedFitter|API\.(?:CallBridgeFeature|RefreshBridge|PlaceBridgeWindow|UpdateBridgePoint|HasBridgeMethods))\s*\(\s*'
OWNER = r'("[\w.-]+"|ID)\s*,'

PRIMARY = re.compile(r'\bShared\.New(?:AnchorFitter|PairFitter|PopupStack)\s*\(')


def source(path):
    return TOKEN.sub(lambda m: " " if m[0].startswith("--") else m[0], path.read_text(encoding="utf-8-sig"))


def code(text):
    return TOKEN.sub(lambda m: '""' + "\n" * m[0].count("\n"), text)


def writes(text):
    # Bind review to the specific statements, including receivers and arguments.
    lines = [line.strip() for line, masked in zip(text.splitlines(), code(text).splitlines()) if WRITE.search(masked)]
    return hashlib.sha256("\n".join(lines).encode()).hexdigest()[:16] if lines else None

# These are reviewed operations, never blanket exemptions for their folders.
REVIEWED = {
    "Chattynator/Bridge.lua": ("c7888ded5810de35", "Only the two corners of the anonymous Offhand zone reference are offset. Provider window changes use guarded placement. See [chat zone tests](../tests/workspace-chattynator.lua)."),
    "Shared/DefaultAnchors.lua": ("f15b61db4fd6def6", "Shared writer, fill regions, clip holder and legacy host fallback."),
    "DaylightUI/Core.lua": ("a67b9a18262a7f69", "Bridge-owned game area and layout helpers."),
    "DaylightUI/Placement.lua": ("56c8848a91db0125", "Retarget selected points in place and rebind full-area covers."),
    "DaylightUI/Scenes.lua": ("c949b16a69c0dcf5", "Scene regions, masks and animation layout."),
    "DefaultUIPlusPlus/Layout.lua": ("4ef8aea12c721948", "Temporarily offset a verified DPP zone anchor outside combat. Replay the unchanged tracker holder point once after a clamp change so DPP recalculates height. Restore only matching projections. See [preset tests](../tests/hud-profile-transfer.lua)."),
    "DialogueUI/Bridge.lua": ("41d4fa05487a96a5", "Replay more than two mixed relative anchors under a feature guard."),
    "Shared/HUDPreview.lua": ("80ae6c9a3a8363ee", "Offhand preview controls, confirmation panel and monitor diagrams."),
    "Shared/HUDProfiles.lua": ("6ad81a318f7ac3e2", "Offhand suite chooser, title and buttons inside Mainhand."),
    "ElvUI/Editor.lua": ("65236a92c2a6d200", "Offhand preview overlay and button only. The vendor nudges its own mover."),
    "OpenMap/Recovery.lua": ("825acab08e0a9e45", "Recovery coordinates vendor settings, size, scale and anchors with its own rollback."),
    "WaypointUI/Bridge.lua": ("69d2b0a4e06dd6a6", "Clip holder follows the Mainhand frame."),
}


def check_folder(name, files, errors):
    ids, guarded, kinds = set(), set(), set()
    for path, text in files.items():
        body = code(text)
        constant = re.search(r'\blocal\s+ID(?:\s*,\s*\w+)*\s*=\s*"([\w.-]+)"', text)

        def resolve(token):
            return constant[1] if token == "ID" and constant else token.strip('"')

        def calls(pattern):
            matches = re.findall(pattern + OWNER, text)
            if len(matches) != len(re.findall(pattern, body)):
                errors.append(f"{path}: use a literal owner or local ID")
            return matches

        registrations = calls(REGISTER)
        for method, token in registrations:
            owner = resolve(token)
            ids.add(owner)
            if owner != name and (name, owner) not in {
                ("Questie", "QuestieOptions"), ("EllesmereUI", "EllesmereUIBags"),
                ("ForeverDungeonJournal", "ForeverDungeonJournalAnchors"),
            }:
                errors.append(f"{path}: unexpected registration {owner}")
            kinds.add("data" if method.endswith("AddonData") else "shared" if method.startswith("Shared") else "registry")
        if re.search(r'\bShared\.Register\s*\(', body) and not (
            name == "BigWigs" and 'Shared.Refresh(bridge, "load")' in text
        ):
            errors.append(f"{path}: use Shared.Start for protected startup")
        if re.search(r'\b(?:bridge|Bridge)\s*[:.]\s*Refresh\s*[(,]', re.sub(r'\bfunction\s+\w+[:.]Refresh\s*\(', '', body)):
            errors.append(f"{path}: direct refresh bypasses dispatch")
        if re.search(r'\bAPI\.Register(?:Workspace)?GeometryCallback\s*\(', body) and not re.search(
                r'\bAPI\.(?:CallBridgeFeature|RefreshBridge)\s*\(', body):
            errors.append(f"{path}: geometry callback needs guarded dispatch")
        if re.search(r'\.\s*SetWindowPoint\b', body):
            errors.append(f"{path}: use guarded placement for options")
        for args in re.findall(r'\bFit(?:PaddedWindow|AddonOptions)\s*\(([^)]*)\)', text):
            owner = re.fullmatch(r'[^,]+,[^,]+,[^,]+,\s*("[\w.-]+"|ID)\s*', args)
            if not owner:
                errors.append(f"{path}: supply the options fitter owner")
            else:
                guarded.add(resolve(owner[1]))
                kinds.add("options")
        if PRIMARY.search(body):
            kinds.add("anchor")
            if len(PRIMARY.findall(body)) != 1 or not re.search(
                    r'local\s+fitter\s*=\s*' + PRIMARY.pattern, body) or not re.search(
                    r'Shared\.(?:Start|Register)\s*\([^,]+,\s*\w+\s*,\s*fitter\b', body):
                errors.append(f"{path}: attach the primary fitter and use NewOwnedFitter for extras")
        rects = re.findall(r'Shared\.NewRectFitter\s*\(\s*\{.*?\}\s*,\s*("[\w.-]+"|ID)\s*\)', text, re.S)
        if len(rects) != len(re.findall(r'Shared\.NewRectFitter\s*\(', body)):
            errors.append(f"{path}: supply the rect fitter owner")
        for token in rects:
            kinds.add("rect")
            guarded.add(resolve(token))
        labels = {"NewOwnedFitter":"secondary", "CallBridgeFeature":"feature", "RefreshBridge":"dispatch",
                  "PlaceBridgeWindow":"placement", "UpdateBridgePoint":"in-place", "HasBridgeMethods":"probe"}
        for method, token in calls(GUARD):
            guarded.add(resolve(token))
            kinds.add(labels[method.split(".")[1]])
        for provider in ("bag", "map"):
            if re.search(r'\b' + provider + r'Provider\s*=', body):
                kinds.add(provider)
        if writes(text):
            kinds.add("special")
        data = {resolve(t) for m, t in registrations if m == "API.RegisterAddonData"}
        active = {resolve(t) for m, t in registrations if m in ("API.RegisterBridge", "Shared.Start")}
        if data - active:
            if re.search(r'\b(?:CreateFrame|hooksecurefunc|C_Timer\.\w+)\s*\(', body):
                errors.append(f"{path}: keep data declarations free of hooks, frames and timers")
    if not ids:
        errors.append(f"{name}: no recognized registration")
    for owner in guarded - ids:
        errors.append(f"{name}: guard owner {owner} is not registered here")
    return ids, kinds


def audit(root):
    errors = []
    paths = sorted((root / "Bridges").rglob("*.lua"))
    expected = {p.relative_to(root).as_posix() for p in paths}
    manifests = sorted(root.glob("Offhand*.toc"))
    reference = None
    if not manifests:
        errors.append("Missing addon manifests")
    for toc in manifests:
        lines = [line.strip().replace("\\", "/") for line in toc.read_text(encoding="utf-8-sig").splitlines()]
        loaded = [line for line in lines if line.startswith("Bridges/")]
        if not loaded or loaded[0] != ORDER[-1] or any(lines.count(p) != 1 for p in ORDER) or not (
                lines.index(ORDER[0]) < lines.index(ORDER[1]) < lines.index(ORDER[2])):
            errors.append(f"{toc.name}: load resilience, registry and shared helpers in order")
        if set(loaded) != expected or len(loaded) != len(expected):
            errors.append(f"{toc.name}: duplicate or missing bridge files {sorted(expected.symmetric_difference(loaded))}")
        if reference is not None and loaded != reference:
            errors.append(f"{toc.name}: bridge order differs from the other manifests")
        reference = loaded

    groups = collections.defaultdict(dict)
    for path in paths:
        key = path.relative_to(root / "Bridges").as_posix()
        folder = key.split("/")[0]
        text = source(path)
        if writes(text) != REVIEWED.get(key, (None,))[0]:
            errors.append(f"{key}: changed direct anchor write, use guarded placement or review the special case")
        if folder == "Shared":
            if key not in ("Shared/DefaultAnchors.lua", "Shared/WrathActionBars.lua",
                           "Shared/HUDGeometry.lua", "Shared/HUDPreview.lua", "Shared/HUDProfiles.lua"):
                errors.append(f"{key}: review new shared helpers explicitly")
        else:
            groups[folder][key] = text

    tests = collections.defaultdict(set)
    for test in (root / "tests").glob("*.lua"):
        if test.name in ("manifests.lua", "bridges-contract.lua", "bridge-builtin-load.lua"):
            continue
        for folder in re.findall(r'Bridges/([\w.-]+)/', source(test)):
            tests[folder].add(test.name)
    rows = []
    counts = collections.Counter()
    for folder, files in sorted(groups.items(), key=lambda pair: pair[0].lower()):
        ids, kinds = check_folder(folder, files, errors)
        counts.update(kinds)
        if not tests[folder]:
            errors.append(f"{folder}: add a Lua regression referencing the integration path")
        fixture = min(tests[folder], default="", key=lambda f: (folder.lower() not in f.lower(), len(f), f))
        rows.append(f"| [{folder}](../Bridges/{folder}/) | {', '.join(sorted(ids))} | "
                    f"{', '.join(sorted(kinds))} | [{fixture}](../tests/{fixture}) |")
    report = [
        "# Built-in bridge resilience audit", "",
        "Generated by `python scripts/audit-addon-bridges.py --write`. See the [integration standard](ADDON-RESILIENCE.md).", "",
        f"Reviewed {len(paths)} Lua files across {len(groups)} integration folders and Shared in {len(manifests)} manifests.",
        "Each count below is a number of folders. Some use several paths.", "",
        " | ".join(f"**{key}** {counts[key]}" for key in sorted(counts)), "",
        "Shared startup and direct registry callbacks use core isolation. Data covers declarative registrations. "
        "Anchor, secondary and rect denote owned fitters. Placement and in-place denote verified writes. "
        "Options identifies shared window fitting. Probe means an explicit provider method check. "
        "Feature and dispatch mark additional protected entry points. "
        "Bag and map indicate provider declarations. Special operations are listed below.", "",
        "This source check finds conventional call sites and a Lua test referencing each folder. "
        "It cannot prove execution, ownership, provider semantics or live combat safety. "
        "The shared Wrath helper also guards Bartender4 and Dominos independently. "
        "Manual, fixed and scanned rules have [separate tests](../tests/learned-addon-windows.lua).", "",
        "## Reviewed direct writes", "",
    ]
    report += [f"- [{key}](../Bridges/{key}) {note}" for key, (_, note) in REVIEWED.items()]
    report += ["", "## Folders", "", "| Integration | Registration IDs | Paths | Example fixture |", "|---|---|---|---|", *rows, ""]
    return "\n".join(report), errors


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="Verify the checked-in report (default)")
    mode.add_argument("--write", action="store_true", help="Regenerate the inventory after review")
    args = parser.parse_args()
    report, errors = audit(ROOT)
    path = ROOT / REPORT
    if not errors and args.write:
        path.write_text(report, encoding="utf-8")
    elif not path.is_file() or path.read_text(encoding="utf-8") != report:
        errors.append(f"{REPORT} is stale. Review and run {Path(__file__).name} --write")
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(report.splitlines()[4])
    return 0


if __name__ == "__main__":
    sys.exit(main())
