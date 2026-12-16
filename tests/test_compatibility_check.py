import importlib.util
import json
from argparse import Namespace
from pathlib import Path
import tempfile
import unittest

spec = importlib.util.spec_from_file_location("compatibility_check", Path(__file__).resolve().parents[1] / "scripts/check-compatibility.py")
check = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check)


class CompatibilityChecks(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name).resolve()
        (self.root / "Core").mkdir()
        (self.root / "Core/Test.lua").write_text("return true\n")
        (self.root / "Evidence.md").write_text("Observed live behavior")
        self.toc = self.root / "Offhand_Forever.toc"

    def test_shared_file_can_load_once_per_client_manifest(self):
        self.toc.write_text("## Interface: 16001\nCore\\Test.lua\n")
        other = self.root / "Offhand_Mainline.toc"
        other.write_text("Core/Test.lua\n")
        self.assertEqual(check.manifest_files(self.root, self.toc), check.manifest_files(self.root, other))

    def test_duplicate_toc_paths_are_rejected_after_normalization(self):
        self.toc.write_text("Core/Test.lua\nCore\\.\\Test.lua\n")
        with self.assertRaisesRegex(ValueError, "duplicate runtime load"):
            check.manifest_files(self.root, self.toc)

    def test_nested_xml_cannot_load_a_script_twice(self):
        (self.root / "Root.xml").write_text('<Ui xmlns="http://www.blizzard.com/wow/ui/"><Script file="Core/Test.lua"/></Ui>')
        self.toc.write_text("Root.xml\nCore/Test.lua\n")
        with self.assertRaisesRegex(ValueError, "duplicate runtime load"):
            check.manifest_files(self.root, self.toc)

    def test_recursive_xml_is_rejected(self):
        (self.root / "Root.xml").write_text('<Ui><Include file="Root.xml"/></Ui>')
        self.toc.write_text("Root.xml\n")
        with self.assertRaisesRegex(ValueError, "duplicate runtime load"):
            check.manifest_files(self.root, self.toc)

    def test_missing_and_external_load_paths_are_rejected(self):
        for name in ("Missing.lua", "../Outside.lua"):
            self.toc.write_text(name)
            with self.assertRaisesRegex(ValueError, "Missing or external"):
                check.manifest_files(self.root, self.toc)

    def test_line_endings_do_not_invalidate_source_evidence(self):
        self.assertEqual(check.source_hash(b"return true\n"), check.source_hash(b"return true\r\n"))

    def test_source_change_requires_new_live_evidence(self):
        receipt = {"schema": 1, "hash_mode": "utf8-lf", "id": "test", "client": "Forever 70959", "scope": "test",
                   "cases": ["escape"], "evidence": "Evidence.md",
                   "source_fingerprints": {"Core/Test.lua": check.source_hash(b"return true\n")}}
        self.assertFalse(check.live_status(self.root, receipt)["retest_required"])
        (self.root / "Core/Test.lua").write_text("return false\n")
        status = check.live_status(self.root, receipt)
        self.assertTrue(status["retest_required"])
        self.assertEqual(status["changed_files"], ["Core/Test.lua"])

    def test_empty_receipt_cannot_claim_live_coverage(self):
        with self.assertRaises(ValueError):
            check.live_status(self.root, {"schema": 1, "hash_mode": "utf8-lf", "source_fingerprints": {}})

    def test_active_scopes_require_resilience_coverage_when_present(self):
        guards = ["Core/AddonResilience.lua", "Core/Bridges.lua", "Core/PopupBounds.lua"]
        for guard in guards:
            (self.root / guard).write_text("return true\n")
        for scope in ("forever-backpack-release", "forever-workspace-restart"):
            receipt = {"schema": 1, "hash_mode": "utf8-lf", "id": scope, "client": "Forever",
                       "scope": "test", "cases": ["Restored"], "evidence": "Evidence.md",
                       "source_fingerprints": {"Core/Test.lua": check.source_hash(b"return true\n")}}
            self.assertEqual(check.live_status(self.root, receipt)["changed_files"], guards)
            for guard in guards:
                receipt["source_fingerprints"][guard] = check.source_hash(b"return true\n")
            self.assertFalse(check.live_status(self.root, receipt)["retest_required"])

    def test_release_pass_tracks_backpack_outcomes_and_ignores_historical_receipts(self):
        directory = self.root / "tests/compatibility"
        directory.mkdir(parents=True)
        restart = {"schema": 1, "hash_mode": "utf8-lf", "id": "forever-workspace-restart", "client": "Forever",
                   "scope": "restart", "cases": ["Restored"], "evidence": "Evidence.md",
                   "source_fingerprints": {"Core/Test.lua": check.source_hash(b"return true\n")}}
        (directory / "forever-workspace-restart.json").write_text(json.dumps(restart))
        (directory / "forever-native-real-escape.json").write_text("archived independently")
        backpack_file = directory / "forever-backpack-release.json"
        backpack = {**restart, "id": "forever-backpack-release", "cases": {}, "package_sha256": None}
        backpack_file.write_text(json.dumps(backpack))
        status, restart_status = check.release_live_evidence(self.root)
        self.assertTrue(status["retest_required"])
        self.assertEqual(set(status["pending_cases"]), set(check.BACKPACK_RELEASE_CASES))
        self.assertFalse(restart_status["retest_required"])

        backpack["cases"]["native-to-baganator"] = "Baganator reopened on Offhand"
        backpack_file.write_text(json.dumps(backpack))
        with self.assertRaisesRegex(ValueError, "ZIP SHA-256"):
            check.release_live_evidence(self.root)
        backpack["package_sha256"] = "a" * 64
        for name in check.BACKPACK_RELEASE_SOURCES:
            path = self.root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("return true\n")
            backpack["source_fingerprints"][name] = check.source_hash(path.read_bytes())
        backpack_file.write_text(json.dumps(backpack))
        self.assertEqual(check.release_live_evidence(self.root)[0]["pending_cases"],
                         ["bag-key-keep-open", "closed-reload-and-reopen"])
        backpack["cases"].update({"bag-key-keep-open": "B retained the open bag",
                                   "closed-reload-and-reopen": "Closed on reload, B reopened on Offhand"})
        backpack_file.write_text(json.dumps(backpack))
        self.assertFalse(check.release_live_evidence(self.root, "a" * 64)[0]["retest_required"])
        self.assertTrue(check.release_live_evidence(self.root, "b" * 64)[0]["package_mismatch"])
        # The source can be unchanged across ZIPs. Both runs must cover the one being promoted.
        self.assertTrue(check.release_live_evidence(self.root, "a" * 64)[1]["retest_required"])
        restart["package_sha256"] = "b" * 64
        (directory / "forever-workspace-restart.json").write_text(json.dumps(restart))
        bag, workspace = check.release_live_evidence(self.root, "a" * 64)
        self.assertFalse(bag["retest_required"])
        self.assertTrue(workspace["package_mismatch"])
        self.assertTrue(workspace["retest_required"])
        self.assertFalse(check.release_live_evidence(self.root, "b" * 64)[1]["retest_required"])
        (self.root / "Core/BagPersistence.lua").write_text("return false\n")
        self.assertTrue(check.release_live_evidence(self.root, "a" * 64)[0]["retest_required"])

    def test_workspace_restart_receipt_tracks_logout_login_and_panel_restore(self):
        path = check.ROOT / "tests/compatibility/forever-workspace-restart.json"
        receipt = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(receipt["id"], "forever-workspace-restart")
        essential = {"Core/Init.lua", "Core/Config.lua", "Core/Viewport.lua", "Core/Canvas.lua",
                     "Core/CanvasPanelPlacement.lua", "Core/CanvasPersistence.lua",
                     "Core/CanvasBackpackState.lua", "Core/CanvasForeverBags.lua", "Core/CanvasForeverMap.lua"}
        self.assertFalse(essential.difference(receipt["source_fingerprints"]))
        self.assertEqual(set(receipt["openmap_provider"]["source_fingerprints"]), set(check.OPENMAP_SOURCES))

    def test_vendor_update_invalidates_restart_evidence_with_unchanged_offhand(self):
        installed = self.root / "_forever_/Interface/AddOns/Offhand"
        installed.mkdir(parents=True)
        provider = installed.parent / "openmap"
        (provider / "map").mkdir(parents=True)
        hashes = {}
        for name in check.OPENMAP_SOURCES:
            data = b"## Version: v0.8.16\n" if name.endswith(".toc") else b"return true\n"
            (provider / name.lower()).write_bytes(data.replace(b"\n", b"\r\n"))
            hashes[name] = check.source_hash(data)
        restart = {"schema": 1, "hash_mode": "utf8-lf", "id": "forever-workspace-restart", "client": "Forever",
                   "scope": "restart", "cases": ["Restored"], "evidence": "Evidence.md",
                   "source_fingerprints": {"Core/Test.lua": check.source_hash(b"return true\n")},
                   "openmap_provider": {"version": "v0.8.16", "source_fingerprints": hashes}}
        directory = self.root / "tests/compatibility"
        directory.mkdir(parents=True)
        (directory / "forever-workspace-restart.json").write_text(json.dumps(restart))
        backpack = {**restart, "id": "forever-backpack-release", "cases": {}, "package_sha256": None}
        (directory / "forever-backpack-release.json").write_text(json.dumps(backpack))
        bags, workspace = check.release_live_evidence(self.root, installed=installed)
        self.assertFalse(workspace["retest_required"])
        self.assertEqual(workspace["openmap_provider"]["state"], "matches")

        # A same-version vendor hotfix must also require a new workspace check.
        (provider / "map/window.lua").write_text("return false\n")
        unchanged_bags, workspace = check.release_live_evidence(self.root, installed=installed)
        self.assertEqual(bags, unchanged_bags)
        self.assertTrue(workspace["retest_required"])
        self.assertEqual(workspace["changed_files"], [])  # Offhand's own bytes still match.
        self.assertEqual(workspace["openmap_provider"]["changed_files"], ["Map/Window.lua"])

        (provider / "openmap.toc").write_text("## Version: v0.8.17\n")
        (provider / "map/window.lua").unlink()
        status = check.openmap_status(installed, restart)
        self.assertEqual(status["installed_version"], "v0.8.17")
        self.assertEqual(status["changed_files"], ["OpenMap.toc", "Map/Window.lua (missing)"])

    def test_openmap_comparison_distinguishes_absence_from_uninspected_installs(self):
        self.assertEqual(check.openmap_status(None, {})["state"], "not-compared")
        staged = self.root / "staging/Offhand"
        self.assertEqual(check.openmap_status(staged, {})["state"], "not-compared")
        forever = self.root / "_forever_/Interface/AddOns/Offhand"
        self.assertEqual(check.openmap_status(forever, {})["state"], "different")
        retail = self.root / "_retail_/Interface/AddOns/Offhand"
        (retail.parent / "OpenMap").mkdir(parents=True)
        self.assertEqual(check.openmap_status(retail, {})["state"], "not-applicable")
        (staged.parent / "OpenMap").mkdir(parents=True)
        with self.assertRaisesRegex(ValueError, "Incomplete OpenMap"):
            check.openmap_status(staged, {})

    def test_ci_cannot_silently_skip_a_missing_map_escape_suite(self):
        self.toc.write_text("Core/Test.lua\n")
        (self.root / "Bindings.xml").write_text("<Bindings/>")
        suites = self.root / "tests"
        suites.mkdir()
        (suites / "forever-workspace-restart.lua").touch()
        with self.assertRaisesRegex(ValueError, r"Missing required regression suite: tests/forever-map-escape\.lua"):
            check.run_checks(self.root, Namespace(skip_lua_tests=True))

    def test_missing_evidence_cannot_claim_live_coverage(self):
        receipt = {"schema": 1, "hash_mode": "utf8-lf", "id": "test", "client": "Forever 70959", "scope": "test",
                   "cases": ["escape"], "evidence": "Missing.md",
                   "source_fingerprints": {"Core/Test.lua": check.source_hash(b"return true\n")}}
        with self.assertRaisesRegex(ValueError, "Missing or external"):
            check.live_status(self.root, receipt)

    def test_installed_comparison_excludes_only_known_generated_files(self):
        target = self.root / "installed"
        (target / "Core").mkdir(parents=True)
        source = self.root / "Core/Test.lua"
        (target / "Core/Test.lua").write_bytes(source.read_bytes())
        generated = self.root / "Core/ForeverState.lua"
        generated.write_text("generated")
        self.assertEqual(check.installed_differences(self.root, target, {source, generated}), [])
        (target / "Core/Test.lua").write_text("different")
        self.assertEqual(check.installed_differences(self.root, target, {source, generated}), ["Core/Test.lua"])

    def test_window_coverage_bridge_must_exist_but_may_hold_a_measurement(self):
        target = self.root / "installed"
        (target / "Core").mkdir(parents=True)
        bridge = self.root / "Core/CompanionWindowCoverage.lua"
        bridge.write_text("OffhandCompanionWindowCoverage = nil\n")
        self.assertEqual(check.installed_differences(self.root, target, {bridge}), ["Core/CompanionWindowCoverage.lua"])
        (target / "Core/CompanionWindowCoverage.lua").write_text("OffhandCompanionWindowCoverage = {schema=1}\n")
        self.assertEqual(check.installed_differences(self.root, target, {bridge}), [])

    def test_private_candidate_preserves_manifest_order_and_bindings(self):
        target = self.root / "AddOns/Offhand"
        target.mkdir(parents=True)
        manifest = "## Title: Offhand\nCore/Test.lua\nCore/ZoneMap.lua\n"
        self.toc.write_text(manifest)
        bindings = self.root / "Bindings.xml"
        bindings.write_text('<Bindings><Binding name="OFFHAND_NEXT_PANEL_PRESET"/></Bindings>\n')
        files = {self.toc, bindings}
        tagged = manifest.replace("## Title: Offhand\n", "## Title: Offhand [QA workspace]\n## X-Offhand-Candidate: workspace\n")
        installed_toc = target / self.toc.name
        installed_toc.write_text(tagged)
        (target / bindings.name).write_bytes(bindings.read_bytes())
        self.assertEqual(check.installed_differences(self.root, target, files, "workspace"), [])
        self.assertEqual(check.installed_differences(self.root, target, files, "other"), [self.toc.name])
        installed_toc.write_text(tagged.replace("Core/Test.lua\nCore/ZoneMap.lua", "Core/ZoneMap.lua\nCore/Test.lua"))
        (target / bindings.name).write_text("<Bindings/>")
        self.assertEqual(check.installed_differences(self.root, target, files, "workspace"), [bindings.name, self.toc.name])


if __name__ == "__main__":
    unittest.main()
