"""Portable addon checks and freshness reporting for recorded live evidence."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OPTIONAL_GENERATED = {"Core/ForeverState.lua", "Core/CompanionTopology.lua", "Core/CoAWindow.lua", "Core/CoAWindowConfirm.lua"}
COVERAGE_BRIDGE = "Core/CompanionWindowCoverage.lua"
BACKPACK_RELEASE_CASES = ("native-to-baganator", "bag-key-keep-open", "closed-reload-and-reopen")
BACKPACK_RELEASE_SOURCES = {
    "Bridges/Baganator/Bags.lua", "Bridges/DaylightUI/Bags.lua", "Core/BagPersistence.lua",
    "Core/Canvas.lua", "Core/CanvasBackpackState.lua", "Core/CanvasForeverBags.lua",
    "Core/CanvasPanelLifecycle.lua", "Core/Init.lua", "Core/WorkspaceBehavior.lua",
}
OPENMAP_SOURCES = ("OpenMap.toc", "API.lua", "Core.lua", "Init.lua", "Map/Window.lua", "Map/WorldMap.lua")
OTHER_WOW_EDITIONS = {"_retail_", "_classic_", "_classic_era_", "_anniversary_", "_ptr_", "_classic_ptr_", "_beta_", "_classic_beta_"}


def source_hash(data: bytes) -> str:
    text = data.decode("utf-8-sig").replace("\r\n", "\n").replace("\r", "\n")
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def local_file(root: Path, parent: Path, name: str) -> Path:
    path = (parent / name.replace("\\", "/")).resolve()
    if not path.is_relative_to(root.resolve()) or not path.is_file():
        raise ValueError(f"Missing or external addon load path: {name}")
    return path


def manifest_files(root: Path, toc: Path) -> set[Path]:
    """Follow each manifest independently, including nested XML load order."""
    seen: dict[str, Path] = {}

    def visit(parent: Path, name: str) -> None:
        path = local_file(root, parent, name)
        key = path.relative_to(root).as_posix().casefold()
        if key in seen:
            raise ValueError(f"{toc.name}: duplicate runtime load: {key}")
        seen[key] = path
        if path.suffix.lower() == ".xml":
            for element in ET.parse(path).iter():
                tag = element.tag.rsplit("}", 1)[-1]
                if tag in ("Script", "Include") and element.get("file"):
                    visit(path.parent, element.attrib["file"])

    for line in toc.read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            visit(toc.parent, line)
    if not seen:
        raise ValueError(f"{toc.name}: empty runtime load list")
    return set(seen.values())


def live_status(root: Path, receipt: dict) -> dict:
    if receipt.get("schema") != 1 or receipt.get("hash_mode") != "utf8-lf":
        raise ValueError("Unsupported live evidence receipt schema")
    hashes = receipt.get("source_fingerprints")
    if not isinstance(hashes, dict) or not hashes:
        raise ValueError("Live evidence receipt has no source fingerprints")
    changed = []
    # Receipts from earlier releases predate the common callback and
    # placement guards. Keep them readable, but require a new live pass.
    if receipt.get("id") in {"forever-backpack-release", "forever-workspace-restart"}:
        for guard in ("Core/AddonResilience.lua", "Core/Bridges.lua", "Core/PopupBounds.lua"):
            if (root / guard).is_file() and guard not in hashes:
                changed.append(guard)
    for name, expected in hashes.items():
        if not isinstance(expected, str) or len(expected) != 64 or any(c not in "0123456789abcdef" for c in expected):
            raise ValueError(f"Invalid source fingerprint: {name}")
        path = local_file(root, root, name)
        if source_hash(path.read_bytes()) != expected:
            changed.append(name)
    if (not receipt.get("id") or not receipt.get("scope") or not receipt.get("client")
            or not isinstance(receipt.get("cases"), list) or not receipt["cases"]
            or not all(isinstance(case, str) and case for case in receipt["cases"])
            or not isinstance(receipt.get("evidence"), str)):
        raise ValueError("Live evidence receipt lacks cases, client or evidence reference")
    local_file(root, root, receipt["evidence"])
    return {
        "id": receipt["id"], "client": receipt["client"], "scope": receipt["scope"],
        "retest_required": bool(changed), "changed_files": sorted(changed),
        "deferred": receipt.get("deferred", []),
    }


def addon_child(directory: Path, name: str) -> Path:
    """Compare Windows addon paths the same way in a Linux checkout or staging folder."""
    path = directory / name
    if path.exists() or not directory.is_dir():
        return path
    matches = [p for p in directory.iterdir() if p.name.casefold() == name.casefold()]
    if len(matches) > 1:
        raise ValueError(f"Ambiguous addon path: {path}")
    return matches[0] if matches else path


def openmap_status(installed: Path | None, receipt: dict) -> dict:
    if installed is None:
        return {"state": "not-compared", "reason": "pass --installed to compare the Forever installation"}

    addons = installed.absolute().parent
    edition = ""
    if addons.name.casefold() == "addons" and addons.parent.name.casefold() == "interface":
        edition = addons.parent.parent.name.casefold()
    if edition in OTHER_WOW_EDITIONS:
        return {"state": "not-applicable", "reason": f"{edition} is outside the Forever workspace check"}
    provider = addon_child(addons, "OpenMap")
    if not provider.is_dir():
        if edition == "_forever_":
            return {"state": "different", "reason": "OpenMap is missing from the Forever installation"}
        return {"state": "not-compared", "reason": "no OpenMap beside this staged or unidentified installation"}

    expected = receipt.get("openmap_provider")
    if not isinstance(expected, dict):
        raise ValueError("Incomplete OpenMap provider record in the workspace restart receipt")
    version = expected.get("version")
    hashes = expected.get("source_fingerprints")
    if not isinstance(version, str) or not version or not isinstance(hashes, dict) or set(hashes) != set(OPENMAP_SOURCES):
        raise ValueError("Incomplete OpenMap version or source fingerprints in the workspace restart receipt")
    changed = []
    current_version = None
    for name in OPENMAP_SOURCES:
        if not isinstance(hashes[name], str) or not re.fullmatch(r"[a-f0-9]{64}", hashes[name]):
            raise ValueError(f"Invalid OpenMap source fingerprint: {name}")
        path = provider
        for part in Path(name).parts:
            path = addon_child(path, part)
        if not path.is_file():
            changed.append(name + " (missing)")
            continue
        data = path.read_bytes()
        if source_hash(data) != hashes[name]:
            changed.append(name)
        if name == "OpenMap.toc":
            match = re.search(r"^##[ \t]*Version[ \t]*:[ \t]*([^\r\n]+)", data.decode("utf-8-sig"), re.I | re.M)
            if match:
                current_version = match[1].strip()
    return {"state": "different" if changed or current_version != version else "matches",
            "expected_version": version, "installed_version": current_version, "changed_files": changed}


def release_live_evidence(root: Path, package_sha256: str | None = None, installed: Path | None = None) -> list[dict]:
    # Older receipts are historical evidence. Only these scopes gate promotion.
    directory = root / "tests/compatibility"
    restart = json.loads(local_file(root, directory, "forever-workspace-restart.json").read_text(encoding="utf-8"))
    backpack = json.loads(local_file(root, directory, "forever-backpack-release.json").read_text(encoding="utf-8"))
    if restart.get("id") != "forever-workspace-restart" or backpack.get("id") != "forever-backpack-release":
        raise ValueError("Unexpected live release evidence ID")
    cases = backpack.get("cases")
    if not isinstance(cases, dict) or set(cases).difference(BACKPACK_RELEASE_CASES):
        raise ValueError("Invalid backpack release cases")
    pending = [name for name in BACKPACK_RELEASE_CASES if name not in cases]
    if cases:
        digest = backpack.get("package_sha256")
        if not isinstance(digest, str) or not re.fullmatch(r"[a-f0-9]{64}", digest):
            raise ValueError("Backpack release observations require the tested ZIP SHA-256")
        status = live_status(root, {**backpack, "cases": list(cases.values())})
        if BACKPACK_RELEASE_SOURCES.difference(backpack["source_fingerprints"]):
            raise ValueError("Backpack release observations lack source fingerprints for the tested bag paths")
        if package_sha256 is not None and digest != package_sha256:
            status["package_mismatch"] = True
            status["retest_required"] = True
    else:
        status = {"id": backpack["id"], "client": backpack["client"], "scope": backpack["scope"],
                  "retest_required": True, "changed_files": [], "deferred": []}
    status["pending_cases"] = pending
    if pending:
        status["retest_required"] = True
    restart_status = live_status(root, restart)
    if package_sha256 is not None and restart.get("package_sha256") != package_sha256:
        restart_status["package_mismatch"] = True
        restart_status["retest_required"] = True
    provider = openmap_status(installed, restart)
    restart_status["openmap_provider"] = provider
    if provider["state"] == "different":
        restart_status["retest_required"] = True
    return [status, restart_status]


def installed_differences(root: Path, installed: Path, files: set[Path], candidate_id: str | None = None) -> list[str]:
    changed = []
    for path in sorted(files):
        name = path.relative_to(root).as_posix()
        if name in OPTIONAL_GENERATED:
            continue
        target = installed / name
        if name == COVERAGE_BRIDGE and target.is_file():
            continue
        expected = path.read_text(encoding="utf-8-sig")
        if candidate_id and path.parent == root and path.suffix == ".toc":
            # package.ps1 adds this exact title suffix and marker to the main
            # addon's six TOCs. Load order and all other metadata still matter.
            expected, titles = re.subn(r"(?m)^(## Title:.*)\n", lambda title:
                f"{title[1]} [QA {candidate_id}]\n## X-Offhand-Candidate: {candidate_id}\n", expected)
            if titles != 1:
                raise ValueError(f"Expected one addon title in {name}")
        if not target.is_file() or expected != target.read_text(encoding="utf-8-sig"):
            changed.append(name)
    return changed


def run_checks(root: Path, args: argparse.Namespace) -> dict:
    manifests = sorted(root.glob("Offhand*.toc"))
    if not manifests:
        raise ValueError("No Offhand manifests found")
    # Bindings.xml is loaded implicitly by WoW. Compare it and the actual
    # client manifests as well as their targets before accepting a live install.
    files = set(manifests) | {local_file(root, root, "Bindings.xml")}
    for toc in manifests:
        files.update(manifest_files(root, toc))
    suites = sorted((root / "tests").glob("*.lua"))
    for name in ("forever-workspace-restart.lua", "forever-map-escape.lua"):
        if root / "tests" / name not in suites:
            raise ValueError(f"Missing required regression suite: tests/{name}")
    compiler = args.luac or shutil.which("luac") or shutil.which("luac.exe")
    if not compiler:
        raise ValueError("Lua 5.1 compiler required; pass --luac")
    version = subprocess.run([compiler, "-v"], capture_output=True, text=True, check=True)
    if "Lua 5.1" not in version.stdout + version.stderr:
        raise ValueError("Use the supported Lua 5.1 compiler")
    lua_files = sorted(p for p in files if p.suffix.lower() == ".lua")
    for path in lua_files:
        subprocess.run([compiler, "-p", str(path)], check=True)
    if not args.skip_lua_tests:
        runtime = args.lua or shutil.which("lua") or shutil.which("lua.exe")
        if not runtime:
            raise ValueError("Lua 5.1 runtime required; pass --lua")
        version = subprocess.run([runtime, "-v"], capture_output=True, text=True, check=True)
        if "Lua 5.1" not in version.stdout + version.stderr:
            raise ValueError("Use the supported Lua 5.1 runtime")
        for suite in suites:
            subprocess.run([runtime, str(suite)], cwd=root, check=True, stdout=subprocess.DEVNULL)
    package_sha256 = hashlib.sha256(args.package.read_bytes()).hexdigest() if args.package else None
    status = release_live_evidence(root, package_sha256, Path(args.installed) if args.installed else None)
    installed = installed_differences(root, Path(args.installed).resolve(), files, args.candidate_id) if args.installed else []
    return {
        "manifests": len(manifests), "runtime_lua_files": len(lua_files),
        "lua_suites": len(suites), "lua_suites_run": not args.skip_lua_tests,
        "live_evidence": status, "installed_differences": installed,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lua", help="Lua 5.1 executable")
    parser.add_argument("--luac", help="Lua 5.1 compiler")
    parser.add_argument("--skip-lua-tests", action="store_true", help="CI already runs every Lua suite separately")
    parser.add_argument("--installed", help="Optional installed Offhand folder to compare before live QA")
    parser.add_argument("--candidate-id", help="Expected private QA tag from package.ps1 -CandidateId")
    parser.add_argument("--package", type=Path, help="Compare backpack and restart observations with the exact addon ZIP tested")
    parser.add_argument("--require-fresh-live", action="store_true",
                        help="Fail if recorded live evidence predates the relevant source; does not certify deferred cases")
    parser.add_argument("--report", help="Optional JSON report output path")
    parser.add_argument("--require-unchanged-providers", action="store_true",
                        help="Fail on changes to installed Forever provider sources or versions")
    args = parser.parse_args()
    if args.candidate_id is not None and (not args.installed or not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._-]{0,47}", args.candidate_id)):
        parser.error("--candidate-id requires --installed and a valid package candidate ID")
    try:
        result = run_checks(ROOT, args)
        if args.installed:
            addons = Path(args.installed).resolve().parent
            if addons.parent.parent.name.casefold() == "_forever_" or args.require_unchanged_providers:
                from bridge_updates import compare, display
                result["provider_updates"] = compare(addons)
                display(result["provider_updates"])
        elif args.require_unchanged_providers:
            parser.error("--require-unchanged-providers requires --installed")
        if args.report:
            report = Path(args.report)
            report.parent.mkdir(parents=True, exist_ok=True)
            report.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
        print(f"PASS: {result['manifests']} manifests, {result['runtime_lua_files']} runtime Lua files, "
              f"{result['lua_suites']} Lua suites ({'run' if result['lua_suites_run'] else 'handled separately'}).")
        for status in result["live_evidence"]:
            state = "RETEST REQUIRED" if status["retest_required"] else "RECORDED SOURCE MATCHES"
            print(f"{state}: {status['id']} ({status['client']})")
            if status.get("pending_cases"):
                print("  Awaiting live results: " + ", ".join(status["pending_cases"]))
            if status.get("package_mismatch"):
                print("  Tested addon ZIP SHA-256 differs from --package")
            if provider := status.get("openmap_provider"):
                print(f"  OpenMap: {provider['state']}", end="")
                if "reason" in provider:
                    print(f" ({provider['reason']})")
                else:
                    print(f" (installed {provider['installed_version'] or 'unknown'}, tested {provider['expected_version']})")
                for name in provider.get("changed_files", []):
                    print(f"    OpenMap/{name}")
                if provider["state"] == "different":
                    print("    Recheck OpenMap size, quest pane and placement through the Forever workspace restarts.")
            for name in status["changed_files"]:
                print(f"  {name}")
            if status["deferred"]:
                print("  Still deferred: " + ", ".join(status["deferred"]))
        if args.require_unchanged_providers:
            updates = result["provider_updates"]
            if not updates["checked"] or updates["review"]:
                print("Provider review required or no supported providers found")
                return 1
        if result["installed_differences"]:
            print("Installed addon differs from this checkout:")
            for name in result["installed_differences"]:
                print(f"  {name}")
            return 1
        if args.require_fresh_live and any(s["retest_required"] for s in result["live_evidence"]):
            return 1
        return 0
    except (ValueError, OSError, ET.ParseError, subprocess.CalledProcessError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
