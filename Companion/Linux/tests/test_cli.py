"""The command line, run against a temporary settings folder (no display needed)."""
import io
import json
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from offhand_companion import cli, core  # noqa: E402
from offhand_companion.geometry import Display, Rect  # noqa: E402

WIDE = [Display(1, "HDMI-2", Rect(0, 0, 5120, 1440), primary=True)]
TWO = [Display(1, "DP-1", Rect(0, 0, 2560, 1440), primary=True), Display(2, "HDMI-1", Rect(2560, 0, 1920, 1080))]


class Cli(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        for name, value in (("CONFIG_FILE", os.path.join(self.tmp.name, "settings.json")),
                            ("CONFIG_DIR", self.tmp.name), ("STATE_DIR", self.tmp.name),
                            ("LOG_FILE", os.path.join(self.tmp.name, "log")),
                            ("AUTOSTART", os.path.join(self.tmp.name, "autostart.desktop"))):
            p = mock.patch.object(core, name, value)
            p.start()
            self.addCleanup(p.stop)
        self.ds = WIDE
        p = mock.patch.object(cli.displays, "current", side_effect=lambda *a, **k: self.ds)
        p.start()
        self.addCleanup(p.stop)

    def run_cli(self, *args):
        out = io.StringIO()
        with redirect_stdout(out):
            code = cli.main(list(args))
        return code, out.getvalue()

    def saved(self):
        with open(core.CONFIG_FILE) as f:
            return json.load(f)

    def test_layout_side_and_custom(self):
        self.assertEqual(self.run_cli("layout", "split")[0], 0)
        self.assertEqual(self.saved()["layout"], "split")
        self.run_cli("side", "left")
        self.assertTrue(self.saved()["game_on_left"])
        code, out = self.run_cli("custom", "--width", "3840", "--workspace", "1280", "--edge", "right")
        self.assertEqual(code, 0)
        self.assertIn("workspace 1280, game 2560", out)
        s = self.saved()
        self.assertEqual((s["layout"], s["partial_width"], s["partial_workspace"], s["partial_edge"]),
                         ("partial", 3840, 1280, "right"))
        code, out = self.run_cli("custom", "--game", "2560", "--workspace", "1280")
        self.assertEqual(code, 0)
        self.assertEqual(self.saved()["partial_width"], 3840)
        code, out = self.run_cli("custom", "--width", "1000", "--workspace", "480")
        self.assertEqual(code, 1)
        self.assertIn("at least 1440", out)

    def test_choose(self):
        self.ds = TWO
        self.assertEqual(self.run_cli("choose", "--mainhand", "DP-1", "--workspace", "HDMI-1")[0], 0)
        self.assertEqual((self.saved()["mainhand"], self.saved()["workspace"]), ("DP-1", "HDMI-1"))
        code, out = self.run_cli("choose", "--mainhand", "DP-9")
        self.assertEqual(code, 1)
        self.assertIn("No display named DP-9", out)

    def test_switches(self):
        self.run_cli("auto", "off")
        self.assertFalse(self.saved()["auto_span"])
        self.run_cli("method", "borderless")
        self.assertEqual(self.saved()["method"], "borderless")
        self.run_cli("autostart", "on")
        self.assertTrue(os.path.exists(core.AUTOSTART))
        self.run_cli("autostart", "off")
        self.assertFalse(os.path.exists(core.AUTOSTART))

    def test_autostart_uses_the_full_path(self):
        with mock.patch("shutil.which", side_effect=lambda n: "/home/me/.local/bin/" + n if n == "offhand-companion"
                        else None), mock.patch.dict(os.environ, {}, clear=False):
            os.environ.pop("CONTAINER_ID", None)
            self.assertEqual(core.autostart_command(), "/home/me/.local/bin/offhand-companion watch")
            with mock.patch.dict(os.environ, {"CONTAINER_ID": "fedora"}):
                self.assertEqual(core.autostart_command(),
                                 "distrobox-enter -n fedora -- /home/me/.local/bin/offhand-companion watch")
        with mock.patch("shutil.which", return_value="/home/my games/bin/offhand-companion"):
            os.environ.pop("CONTAINER_ID", None)
            self.assertTrue(core.autostart_command().startswith('"/home/my games/bin/offhand-companion" '))

    def test_frame(self):
        with mock.patch("offhand_companion.window.find_wow", return_value=7), \
                mock.patch("offhand_companion.window.geometry", return_value=Rect(0, 0, 5120, 1440)), \
                mock.patch.object(core, "write_from_window", return_value=True):
            code, _ = self.run_cli("frame", "5112x1406")
        self.assertEqual(code, 0)
        self.assertEqual(self.saved()["wine_frame"], [4, 30, 4, 4])
        self.assertEqual(self.run_cli("frame", "bad")[0], 1)
        self.run_cli("frame", "none")
        self.assertEqual(self.saved()["wine_frame"], [0, 0, 0, 0])

    def test_folder(self):
        code, out = self.run_cli("folder", self.tmp.name)
        self.assertEqual(code, 1)
        self.assertIn("isn't a WoW folder", out)
        os.makedirs(os.path.join(self.tmp.name, "Interface"))
        self.assertEqual(self.run_cli("folder", self.tmp.name)[0], 0)
        self.assertEqual(self.saved()["wow_folder"], self.tmp.name)

    def test_displays_listing(self):
        code, out = self.run_cli("displays")
        self.assertEqual(code, 0)
        self.assertIn("[name: HDMI-2]", out)


if __name__ == "__main__":
    unittest.main()
