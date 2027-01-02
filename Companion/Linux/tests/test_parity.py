"""Cross-check Linux workspace bridges and state recovery using disposable fixtures."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from offhand_companion import addon, clipping, desktop, forever, layouts, session_state, topology
from offhand_companion.geometry import Display, PlanError, Rect


def plan_for(shared):
    monitors = [Display(1, "Main", Rect(0, 0, 3840, 1440)), Display(2, "Left", Rect(-1280, 0, 1280, 1440))]
    document = {"version": 1, "id": "a"*32, "name": "Desk", "primary": "map",
                "game": ["Main", 960, 0, 2880, 1440] if shared else ["Main", 0, 0, 3840, 1440],
                "workspaces": {"map": ["Main" if shared else "Left", 0, 240, 960, 720]}}
    return document, monitors


class Compatibility(unittest.TestCase):
    def test_malformed_and_future_addon_contracts(self):
        base = "## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Companion-Min-Version: "
        for minimum in ("", "unknown", "2.1.9-beta.12"):
            self.assertFalse(addon.status_from_toc(base + minimum, True).supports_dual_display)
        supported = base + "2.1.9-beta.11\n"
        self.assertFalse(addon.status_from_toc(supported + "## X-Offhand-Topology-Schemas: unknown", True).supports_dual_display)
        self.assertTrue(addon.status_from_toc(supported + "## X-Offhand-Topology-Schemas: 1,2,3", True).supports_dual_display)

    def test_update_check_reads_the_releases_repository(self):
        import io
        import json
        from offhand_companion import updater
        releases = [{"tag_name": "linux-probe-v4.0.0"}, {"tag_name": "v99.0.0", "draft": True}]
        urls = []
        def fetch(req, *a, **kw):
            urls.append(req.full_url)
            return io.BytesIO(json.dumps(releases).encode())
        with patch.object(updater.urllib.request, "urlopen", side_effect=fetch):
            self.assertIn("No eligible", desktop.updates())
            releases.append({"tag_name": "linux-companion-v99.1.0",
                             "assets": [{"name": n} for n in [*updater.ASSETS.values(), "SHA256SUMS.txt"]]})
            self.assertIn("releases/tag/linux-companion-v99.1.0", desktop.updates())
        self.assertIn("api.github.com/repos/N4UX-GIT/Offhand-DualMonitor/releases", urls[0])


class Workspaces(unittest.TestCase):
    def test_coordinate_systems(self):
        for shared, schema in ((False, 2), (True, 3)):
            doc, monitors = plan_for(shared)
            plan = layouts.resolve(doc, monitors)
            self.assertEqual(plan.schema, schema)
            self.assertEqual(plan.workspace_rect.y, 480)
            self.assertEqual(clipping.rectangles(plan, plan.frame)[-1], (0, 240, 960, 720))

    def test_requires_original_resolution_and_separate_regions(self):
        doc, monitors = plan_for(True)
        doc["sizes"] = {"Main": [1920, 1080]}
        with self.assertRaisesRegex(PlanError, "Resolution"):
            layouts.resolve(doc, monitors)
        doc.pop("sizes")
        doc["workspaces"]["map"][1] = 500
        with self.assertRaisesRegex(PlanError, "separate"):
            layouts.resolve(doc, monitors)

    @unittest.skipUnless(os.getenv("OFFHAND_ADDON_ROOT") and shutil.which("lua"), "requires addon checkout and Lua")
    def test_addon_accepts_both_schemas(self):
        source = Path(os.environ["OFFHAND_ADDON_ROOT"]) / "Core/WorkspaceRegions.lua"
        with tempfile.TemporaryDirectory() as tmp:
            for shared in (True, False):
                p = layouts.resolve(*plan_for(shared))
                path = Path(tmp, "bridge.lua")
                path.write_bytes(topology.lua(p, "").encode())
                script = Path(tmp, "read.lua")
                script.write_text('local a={} assert(loadfile(arg[1]))("Offhand",a) dofile(arg[2])\n'
                                  'local r=a.WorkspaceRegions local t=OffhandCompanionTopology\n'
                                  'local v=r:ValidateFlexibleTopology(t) or r:ValidateTopology(t)\n'
                                  'assert(v and v.workspace.id=="map" and v.workspace.y==480)\n')
                subprocess.run(["lua", str(script), str(source), str(path)], check=True)


class Monitoring(unittest.TestCase):
    def test_owned_client_restores_on_disconnect_and_respects_pause(self):
        from offhand_companion import core
        settings = core.Settings(wow_folder="/wow/_retail_")
        watcher = core.Watcher(lambda: settings, say=lambda unused: None)
        watcher.last_displays = [Display(1, "Left", Rect(0, 0, 1920, 1080))]
        identity = {"window": 42, "pid": 7, "start": "1234"}
        record = {"client": identity, "outputs": ["Left", "Right"], "active": True}
        with patch.object(session_state, "load", return_value=record), patch.object(core.window, "client_identity",
                return_value=identity), patch.object(core, "restore") as restore:
            self.assertTrue(watcher.maintain(settings, 42))
            restore.assert_called_once_with(settings, watcher.say, expected=identity)
            restore.reset_mock()
            record["paused"] = True
            self.assertTrue(watcher.maintain(settings, 42))
            restore.assert_not_called()
            self.assertFalse(watcher.maintain(settings, 43))

    def test_two_clients_cannot_write_one_addon_folder(self):
        from offhand_companion import core
        folder = os.path.realpath("game")
        identity = {"window": 2, "pid": 14}
        settings = core.Settings(wow_folder=folder, selected_client=identity)
        with patch.object(core.window, "wow_windows", return_value=[2, 4]), patch.object(core.window,
                "client_identity", return_value=identity), patch.object(session_state, "client_folder", return_value=folder):
            with self.assertRaisesRegex(ValueError, "shares this installation"):
                session_state.check_binding(settings, 2)


class Recovery(unittest.TestCase):
    def test_repair_and_release_ownership(self):
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp, "layout.lua")
            file.write_bytes(b"original")
            topology.update_owned(str(file), tmp, b"confirmed")
            for missing in (False, True):
                if missing:
                    file.unlink()
                else:
                    file.write_bytes(topology.INERT.encode())
                self.assertTrue(topology.repair_owned(str(file), tmp))
                self.assertEqual(file.read_bytes(), b"confirmed")
            file.write_bytes(b"player edit")
            self.assertFalse(topology.repair_owned(str(file), tmp))
            topology.update_owned(str(file), tmp, None)
            self.assertEqual(file.read_bytes(), b"player edit")

    def test_addon_reinstall_does_not_block_the_next_span(self):
        # An addon manager (or a manual install) put the addon's placeholder back over the confirmed layout:
        # the next span, by a new WoW launch, writes the layout instead of failing until Restore.
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp, "layout.lua")
            file.write_bytes(topology.INERT.encode())
            topology.update_owned(str(file), tmp, b"confirmed")
            file.write_bytes(topology.INERT.replace("\r\n", "\n").encode())
            topology.update_owned(str(file), tmp, b"confirmed again")
            self.assertEqual(file.read_bytes(), b"confirmed again")
            self.assertIn("Restored", topology.update_owned(str(file), tmp, None))
            self.assertEqual(file.read_bytes().splitlines(), topology.INERT.encode().splitlines())
        # However the addon was installed: the file gone, or a future release's placeholder with other comments.
        for after in (None, b"-- A newer placeholder, reworded.\nOffhandCompanionTopology = nil\n"):
            with tempfile.TemporaryDirectory() as tmp:
                file = Path(tmp, "layout.lua")
                topology.update_owned(str(file), tmp, b"confirmed")
                if after is None:
                    file.unlink()
                else:
                    file.write_bytes(after)
                topology.update_owned(str(file), tmp, b"confirmed again")
                self.assertEqual(file.read_bytes(), b"confirmed again")
                topology.update_owned(str(file), tmp, None)
                self.assertEqual(file.read_bytes() if file.exists() else None, after)
        # A player's or another tool's own layout still stops the span, and is never overwritten.
        with tempfile.TemporaryDirectory() as tmp:
            file = Path(tmp, "layout.lua")
            topology.update_owned(str(file), tmp, b"confirmed")
            file.write_bytes(b"-- my layout\nOffhandCompanionTopology = { mainhand = 1 }\n")
            with self.assertRaisesRegex(ValueError, "changed outside Companion"):
                topology.update_owned(str(file), tmp, b"confirmed again")
            self.assertEqual(file.read_bytes(), b"-- my layout\nOffhandCompanionTopology = { mainhand = 1 }\n")

    def test_visible_restore_after_unplug(self):
        display = Display(1, "Left", Rect(-1280, 0, 1280, 900))
        self.assertEqual(session_state.visible_rect(Rect(600, 100, 1920, 1080), [display]), display.frame)

    def test_forever_snapshot_guards_and_backup(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp, "_forever_")
            folder = root / "WTF/Account/Player/SavedVariables"
            folder.mkdir(parents=True)
            account = folder / "Offhand.lua"
            account.write_text('OffhandDB = { ["label"] = "player" }')
            char = folder.parent / "Realm/Hero/SavedVariables"
            char.mkdir(parents=True)
            (char / "Offhand.lua").write_text('OffhandCharDB = {characterGUID="Player-123"}')
            target = root / "Interface/AddOns/Offhand/Core/ForeverState.lua"
            target.parent.mkdir(parents=True)
            target.write_bytes(b"original")
            with patch.object(forever, "game_running", return_value=True), self.assertRaisesRegex(ValueError, "Close"):
                forever.snapshot(root)
            with patch.object(forever, "game_running", return_value=False):
                self.assertIn("1 character", forever.snapshot(root))
                self.assertIn("current", forever.snapshot(root))
                self.assertEqual(Path(str(target)+".bak").read_bytes(), b"original")
                previous = target.read_bytes()
                account.write_text("OffhandDB = {} Other = {}")
                with self.assertRaisesRegex(ValueError, "No valid account"):
                    forever.snapshot(root)
                self.assertEqual(target.read_bytes(), previous)
