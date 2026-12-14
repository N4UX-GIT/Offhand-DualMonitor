"""Regression cases for the first public QA candidate."""
import os
from pathlib import Path
from subprocess import CompletedProcess
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from offhand_companion import core, gnome, topology, window
from isolated_home import setUpModule, tearDownModule  # noqa: F401 - settings and log in a temporary folder


class LayoutOwnership(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.target = Path(tmp.name) / "CompanionTopology.lua"
        self.state = Path(tmp.name) / "state"

    def update(self, data):
        return topology.update_owned(str(self.target), str(self.state), data)

    def test_repeated_writes_restore_exact_original(self):
        previous = bytes([255, 13, 10])
        self.target.write_bytes(previous)
        self.update(b"one")
        self.update(b"two")
        self.update(None)
        self.assertEqual(self.target.read_bytes(), previous)
        self.update(None)
        self.assertEqual(self.target.read_bytes(), previous)

    def test_originally_absent(self):
        self.update(b"mine")
        self.update(None)
        self.assertFalse(self.target.exists())

    def test_external_change_and_new_session(self):
        self.update(b"mine")
        self.target.write_bytes(b"updater")
        with self.assertRaises(ValueError):
            self.update(b"new")
        self.update(None)
        self.assertEqual(self.target.read_bytes(), b"updater")
        self.update(b"next")
        self.update(None)
        self.assertEqual(self.target.read_bytes(), b"updater")

    def test_first_run_and_upgrade_are_manual(self):
        with patch.object(core, "CONFIG_FILE", str(self.target)), patch.object(core, "CONFIG_DIR", self.target.parent):
            self.assertFalse(core.Settings.load().auto_span)
            self.target.write_text('{"auto_span": true, "layout": "split"}')
            settings = core.Settings.load()
            self.assertFalse(settings.auto_span)
            self.assertEqual(settings.layout, "split")
            settings.auto_span = True
            settings.save()
            self.assertTrue(core.Settings.load().auto_span)

    def test_ambiguous_clients(self):
        with patch.object(window, "wow_windows", return_value=[7, 8]):
            self.assertIsNone(window.find_wow())
            with self.assertRaisesRegex(window.MultipleWindows, "Select a client"):
                window.find_wow(strict=True)

    def test_replacement_requires_same_process_and_explicit_selection(self):
        original = dict(window=7, pid=84, start="678", boot="current", display=":0")
        new = dict(original, window=11)
        with patch.object(window, "wow_windows", return_value=[11]), patch.object(window, "_with_x", return_value=True), \
             patch.object(window, "client_identity", return_value=new):
            for selection in (dict(selected=original), dict(previous=original)):
                self.assertIsNone(window.find_wow(**selection))
                with self.assertRaisesRegex(window.MultipleWindows, "Select PID 84"):
                    window.find_wow(strict=True, **selection)
            self.assertEqual(window.find_wow(strict=True, selected=new), 11)
            for key in ("pid", "start", "boot", "display"):
                with self.subTest(key=key):
                    unrelated = dict(original, **{key: "different"})
                    self.assertFalse(window.replaced_window(unrelated, new))
                    self.assertEqual(window.find_wow(strict=True, previous=unrelated), 11)

    def test_adjusted_geometry_requires_acceptance(self):
        d = core.Display(1, "A", core.Rect(0, 0, 3840, 1080), primary=True)
        before = core.Rect(10, 10, 1600, 900)
        result = window.PlaceResult(False, "borderless", core.Rect(0, 10, 3840, 1070), "", before)
        said = []
        with patch.object(core, "STATE_DIR", str(self.state)), patch.object(core, "destination"), \
             patch.object(window, "find_wow", return_value=7), patch.object(core.displays, "current", return_value=[d]), \
             patch.object(window, "place", return_value=result), patch.object(core, "_through_helper", return_value=result), \
             patch.object(core, "remember_original"), patch.object(core, "write") as writer:
            self.assertFalse(core.span(core.Settings(layout="split"), said.append))
            writer.assert_not_called()
        self.assertIn("Write Layout From Window", said[-1])

    def test_gnome_preserves_already_hidden_dock(self):
        changes = []
        hidden = {"top": False}

        def read(args):
            output = "false" if args[0] == "gsettings" else (gnome.HIDE_TOP_BAR if hidden["top"] else "")
            return CompletedProcess(args, 0, output, "")

        def top(value):
            hidden["top"] = value
            changes.append(value)
            return True

        with patch.dict(os.environ, XDG_STATE_HOME=str(self.state)), patch.object(gnome, "_run", side_effect=read), \
                patch.object(gnome, "top_bar_installed", return_value=True), patch.object(gnome, "set_top_bar_hidden", side_effect=top), \
                patch.object(gnome, "set_dock_hidden") as dock:
            gnome.while_playing(True)
            gnome.while_playing(True)
            gnome.while_playing(False)
            dock.assert_not_called()
            self.assertEqual(changes, [True, False])

    def test_multiple_installations_require_a_choice(self):
        settings = core.Settings()
        with patch.object(core.addon, "candidate_folders", return_value=["first", "second"]):
            with self.assertRaisesRegex(core.Problem, "Several"):
                core.wow_folder(settings)
            self.assertEqual(settings.wow_folder, "")
