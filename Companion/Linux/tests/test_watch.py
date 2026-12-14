"""The watcher's timing, the session check and the window helpers (no X server needed)."""
import os
import sys
from tempfile import TemporaryDirectory
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from offhand_companion import core, window  # noqa: E402
from isolated_home import setUpModule, tearDownModule  # noqa: E402,F401 - settings and log in a temporary folder
from offhand_companion.geometry import Display, Rect  # noqa: E402

TWO = [Display(1, "A", Rect(0, 0, 1920, 1080)), Display(2, "B", Rect(1920, 0, 1920, 1080))]


class Clock:
    t = 0.0

    def __call__(self):
        return self.t


class WatcherTiming(unittest.TestCase):
    def make(self, auto=True):
        self.clock = Clock()
        self.wid = None
        self.ds = list(TWO)
        self.spans = []
        s = core.Settings(auto_span=auto)
        return core.Watcher(lambda: s, say=lambda m: None, clock=self.clock, find=lambda: self.wid,
                            read_displays=lambda: self.ds, do_span=self.spans.append)

    def test_spans_after_start_delay(self):
        w = self.make()
        w.tick()
        self.wid = 7
        w.tick()
        self.clock.t = core.START_DELAY - 1
        w.tick()
        self.assertEqual(self.spans, [])
        self.clock.t = core.START_DELAY
        w.tick()
        self.assertEqual(len(self.spans), 1)
        self.clock.t += 60
        w.tick()
        self.assertEqual(len(self.spans), 1)

    def test_display_change_spans_again(self):
        w = self.make()
        self.wid = 7
        w.tick()
        self.clock.t = 100
        w.tick()
        self.assertEqual(len(self.spans), 1)
        self.ds = [TWO[0], Display(2, "B", Rect(1920, 0, 2560, 1440))]
        w.tick()
        self.clock.t += core.CHANGE_DELAY
        w.tick()
        self.assertEqual(len(self.spans), 2)

    def test_no_span_when_wow_closes_early(self):
        w = self.make()
        self.wid = 7
        w.tick()
        self.wid = None
        self.clock.t = 100
        w.tick()
        self.assertEqual(self.spans, [])

    def test_off(self):
        w = self.make(auto=False)
        self.wid = 7
        w.tick()
        self.clock.t = 100
        w.tick()
        self.assertEqual(self.spans, [])

    def test_display_change_without_wow_ignored(self):
        w = self.make()
        w.tick()
        self.ds = TWO[:1]
        self.clock.t = 100
        w.tick()
        self.assertEqual(self.spans, [])


class Choosing(unittest.TestCase):
    def test_saved_display_loss_requires_reselection(self):
        third = Display(3, "C", Rect(3840, 0, 1920, 1080))
        for layout in ("auto", "dual", "split", "partial"):
            settings = core.Settings(layout=layout, mainhand="B", workspace="A")
            for connected in ([TWO[0]], [TWO[0], third]):
                with self.subTest(layout=layout, outputs=len(connected)):
                    with self.assertRaisesRegex(core.Problem, "Saved display B is disconnected"):
                        core.preview(settings, connected)
        dual = core.Settings(layout="auto", mainhand="A", workspace="B")
        with self.assertRaisesRegex(core.Problem, "Saved display B is disconnected"):
            core.preview(dual, TWO[:1])
        self.assertEqual(core.preview(dual, TWO).mainhand.output, "A")
        dual.layout = "split"
        self.assertTrue(core.preview(dual, TWO[:1]).split)
        self.assertTrue(core.preview(core.Settings(), TWO[:1]).split)

    def test_default_pair(self):
        ds = [Display(1, "A", Rect(0, 0, 1080, 1920)), Display(2, "B", Rect(1080, 0, 3840, 2160), primary=True),
              Display(3, "C", Rect(4920, 0, 1920, 1080))]
        self.assertEqual(core.default_pair(ds), ("B", "A"))
        self.assertEqual(core.chosen(core.Settings(mainhand="C", workspace="A"), ds), ("C", "A"))
        self.assertEqual(core.chosen(core.Settings(mainhand="C", workspace="C"), ds), ("B", "A"))
        self.assertEqual(core.default_pair(ds[:1]), ("", ""))


class Session(unittest.TestCase):
    def test_kinds(self):
        s = window.session({"XDG_SESSION_TYPE": "wayland", "XDG_CURRENT_DESKTOP": "KDE"})
        self.assertTrue(s.kde_wayland and not s.gnome_wayland)
        s = window.session({"XDG_SESSION_TYPE": "wayland", "XDG_CURRENT_DESKTOP": "ubuntu:GNOME"})
        self.assertTrue(s.gnome_wayland)
        self.assertEqual(s.label, "GNOME on Wayland")
        s = window.session({"WAYLAND_DISPLAY": "wayland-0", "XDG_CURRENT_DESKTOP": "GNOME"})
        self.assertTrue(s.gnome_wayland)
        self.assertEqual(window.session({"DISPLAY": ":0"}).kind, "x11")


class WindowHelpers(unittest.TestCase):
    def test_xwininfo(self):
        text = ("xwininfo: Window id: 0x4000001 \"World of Warcraft\"\n\n"
                "  Absolute upper-left X:  1079\n  Absolute upper-left Y:  -2\n"
                "  Relative upper-left X:  0\n  Relative upper-left Y:  0\n"
                "  Width: 3840\n  Height: 2160\n  Map State: IsViewable\n")
        self.assertEqual(window.parse_xwininfo(text), Rect(1079, -2, 3840, 2160))
        self.assertIsNone(window.parse_xwininfo("nothing"))

    def test_game_class(self):
        # The same cases as N4UX's probe, plus WoW Forever's own program name
        for parts, ok in ((["wow", "wowb.exe"], True), (["wowclassicera.exe"], True), (["wowforever.exe"], True),
                          (["wow.exe", "wow.exe"], True), (["battle.net.exe"], False), (["notwow.exe"], False),
                          (["firefox"], False), (["wow.exe.bak"], False),
                          (["ascension.exe", "Ascension.exe"], True),                 # Project Ascension's game
                          (["ascension launcher.exe"], False), (["ascensionclientservices.exe"], False)):
            self.assertEqual(window.is_game_class(parts), ok, parts)

    def test_proton_windows(self):
        """Proton (Battle.net as a non-Steam game on Bazzite, SteamOS...) names every window in the prefix
        steam_app_<id>: WoW is told from Battle.net by its title, or by the program behind it."""
        from unittest.mock import patch

        class FakeX:
            def __init__(self, wins):
                self.wins = wins

            def classes(self, wid):
                return [c.lower() for c in self.wins[wid][0]]

            def title(self, wid):
                return self.wins[wid][1]

            def pid(self, wid):
                return self.wins[wid][2]

        x = FakeX({
            1: (["steam_app_4008776075", "steam_app_4008776075"], "World of Warcraft", None),   # WoW
            2: (["steam_app_4008776075", "steam_app_4008776075"], "Battle.net", None),           # the launcher
            3: (["steam_app_4008776075", "steam_app_4008776075"], "", 4242),                    # WoW, no title yet
            4: (["wow.exe", "Wine"], "World of Warcraft", None),                                 # plain Wine
            5: (["firefox", "Firefox"], "World of Warcraft - Wowhead", None),                    # a web page
            6: (["steam_app_0", "steam_app_0"], "Some other game", 4343),
            7: (["steam_app_default", "steam_app_default"], "World of Warcraft", None),         # UMU (Faugus), no ID
            8: (["steam_app_default", "steam_app_default"], "Battle.net", None),
        })
        real_open = open

        def fake_open(path, *a, **kw):
            if path == "/proc/4242/cmdline":
                import io
                return io.BytesIO(b"C:\\Program Files (x86)\\World of Warcraft\\_classic_era_\\WowClassic.exe\0-launch\0")
            if path == "/proc/4343/cmdline":
                import io
                return io.BytesIO(b"Z:\\games\\other.exe\0")
            return real_open(path, *a, **kw)

        with patch("builtins.open", side_effect=fake_open):
            found = {wid: window.is_wow_window(x, wid) for wid in x.wins}
        self.assertEqual(found, {1: True, 2: False, 3: True, 4: True, 5: False, 6: False, 7: True, 8: False})

    def test_monitor_indexes(self):
        xin = [Rect(1280, 0, 2560, 1440), Rect(0, 0, 1280, 1440)]
        self.assertEqual(window.monitor_indexes(xin, [Rect(0, 0, 1280, 1440), Rect(1280, 0, 2560, 1440)]), [1, 0])
        self.assertEqual(window.monitor_indexes(xin, [Rect(0, 0, 1920, 1080)]), [])

    def test_kwin_script(self):
        js = window.kwin_script(Rect(0, 0, 4919, 2160), 7)
        self.assertIn("width: 4919", js)
        self.assertIn("forever|t|b)?|ascension)\\.exe$/i", js)
        self.assertNotIn("caption", js)
        self.assertIn("frameGeometry", js)
        self.assertIn("noBorder = true", js)


if __name__ == "__main__":
    unittest.main()


class WatcherKeepsRunning(unittest.TestCase):
    """A failure in one check must not stop the background watcher (it runs for the whole login)."""

    def test_watch_survives_a_failing_check(self):
        from unittest import mock
        ticks = {"n": 0}

        def failing_tick(self):
            ticks["n"] += 1
            raise RuntimeError("X server went away")

        def sleep(_):
            if ticks["n"] >= 3:
                raise KeyboardInterrupt
        with mock.patch.object(core.Watcher, "tick", failing_tick), \
                mock.patch.object(core, "single_watcher_lock", return_value=object()), \
                mock.patch.object(core.time, "sleep", sleep), \
                mock.patch.object(core, "log"), mock.patch("builtins.print"):
            self.assertEqual(core.watch(), 0)
        self.assertEqual(ticks["n"], 3)


class SpanReportsWriteFailures(unittest.TestCase):
    def test_unwritable_layout_is_reported_not_raised(self):
        from unittest import mock
        said = []
        p = core.make_plan(core.Settings(), TWO)
        placed = window.PlaceResult(True, "borderless", p.frame, "", Rect(100, 100, 800, 600))
        with TemporaryDirectory() as state, mock.patch.object(core, "STATE_DIR", state), \
                mock.patch.object(core.displays, "current", return_value=TWO), \
                mock.patch.object(core.window, "find_wow", return_value=7), \
                mock.patch.object(core.window, "place", return_value=placed), \
                mock.patch.object(core, "destination"), mock.patch.object(core, "restore_bounds", return_value=placed.before) as rollback, \
                mock.patch.object(core, "remember_original"), mock.patch.object(core, "log"), \
                mock.patch.object(core, "write", side_effect=PermissionError(13, "Permission denied")), \
                mock.patch.object(core.addon, "candidate_folders", return_value=[]):   # never the tester's own WoW
            self.assertFalse(core.span(core.Settings(), said.append))
        rollback.assert_called_once_with(core.Settings(), 7, placed.before)
        self.assertTrue(any("Permission denied" in m for m in said), said)


class GnomeBars(unittest.TestCase):
    """GNOME's dock and top bar hide only while WoW runs."""
    def make(self, on=True, auto=True):
        self.wid = None
        self.calls = []
        self.s = core.Settings(auto_span=auto, hide_bars_while_playing=on, layout="partial", partial_width=3840,
                               partial_workspace=1280)
        return core.Watcher(lambda: self.s, say=lambda m: None, clock=Clock(), find=lambda: self.wid,
                            read_displays=lambda: list(self.ds), do_span=lambda s: None, bars=self.calls.append)

    ds = [core.Display(1, "HDMI-2", core.Rect(0, 0, 5120, 1440), primary=True)]

    def test_hidden_while_wow_runs_and_back_after(self):
        w = self.make()
        w.tick()                     # no WoW: the desktop as normal (also undoes a hide left from before)
        w.tick()
        self.wid = 7
        w.tick()
        w.tick()
        self.wid = None
        w.tick()
        self.assertEqual(self.calls, [False, True, False])

    def test_works_with_auto_span_off_too(self):
        w = self.make(auto=False)
        self.wid = 7
        w.tick()
        self.assertEqual(self.calls, [True])

    def test_turned_off_while_wow_runs_puts_them_back(self):
        w = self.make()
        self.wid = 7
        w.tick()
        self.s.hide_bars_while_playing = False
        w.tick()
        w.tick()
        self.assertEqual(self.calls, [True, False])

    def test_never_touched_when_not_chosen(self):
        w = self.make(on=False)
        self.wid = 7
        w.tick()
        self.wid = None
        w.tick()
        self.assertEqual(self.calls, [])

    def test_not_hidden_when_wow_goes_full_screen(self):
        ultrawide = list(self.ds)
        for layout, ds in (("dual", list(TWO)), ("split", ultrawide)):
            w = self.make()
            self.s.layout, self.ds = layout, ds
            self.wid = 7
            w.tick()
            self.assertEqual(self.calls, [False], layout)
        w = self.make()
        self.ds = ultrawide
        self.s.partial_width = 5120             # custom, as wide as the display: full screen too
        self.wid = 7
        w.tick()
        self.assertEqual(self.calls, [False])

    def test_layout_changed_to_part_of_the_display_while_playing(self):
        w = self.make()
        self.s.layout = "split"
        self.wid = 7
        w.tick()
        self.s.layout = "partial"
        w.tick()
        self.assertEqual(self.calls, [False, True])

    def test_borderless_by_hand_always_needs_them(self):
        w = self.make()
        self.s.layout, self.s.method = "split", "borderless"
        self.wid = 7
        w.tick()
        self.assertEqual(self.calls, [True])

    def test_watcher_ending_puts_them_back(self):
        w = self.make()
        self.wid = 7
        w.tick()
        w.stopped()
        w.stopped()
        self.assertEqual(self.calls, [True, False])


class LogSize(unittest.TestCase):
    def test_a_full_log_moves_aside_and_only_one_old_one_is_kept(self):
        from unittest import mock
        with TemporaryDirectory() as state, mock.patch.object(core, "STATE_DIR", state), \
                mock.patch.object(core, "LOG_FILE", os.path.join(state, "companion.log")), \
                mock.patch.object(core, "LOG_LIMIT", 100):
            for i in range(30):
                core.log("line %d" % i)
            files = sorted(os.listdir(state))
            self.assertEqual(files, ["companion.log", "companion.log.1"])
            self.assertLessEqual(os.path.getsize(core.LOG_FILE), 100 + 40)
            with open(core.LOG_FILE) as f:
                self.assertTrue(f.read().endswith("line 29\n"))                # the newest line is never lost


class StopWatcher(unittest.TestCase):
    """'offhand-companion stop' ends exactly the running watcher, however it was started."""

    def test_stop_ends_the_watcher(self):
        import subprocess
        import tempfile
        import time as t
        with tempfile.TemporaryDirectory() as state:
            env = dict(os.environ, XDG_STATE_HOME=state)
            root = os.path.join(os.path.dirname(__file__), "..")
            child = subprocess.Popen([sys.executable, "-c",
                                      "import sys, time; sys.path.insert(0, %r)\n"
                                      "from offhand_companion import core\n"
                                      "lock = core.single_watcher_lock(); print('ready', flush=True); time.sleep(60)"
                                      % root], env=env, stdout=subprocess.PIPE, text=True)
            try:
                self.assertEqual(child.stdout.readline().strip(), "ready")
                from unittest import mock
                with mock.patch.object(core, "STATE_DIR", os.path.join(state, "offhand-companion")):
                    self.assertTrue(core.stop_watcher())
                    deadline = t.monotonic() + 5
                    while child.poll() is None and t.monotonic() < deadline:
                        t.sleep(0.05)
                    self.assertIsNotNone(child.poll(), "the watcher is still running")
                    self.assertFalse(core.stop_watcher())          # nothing left to stop
            finally:
                if child.poll() is None:
                    child.kill()
                child.stdout.close()


class HideWineFrame(unittest.TestCase):
    """Wine's title bar pushed off the screen: the window grows by the frame, WoW draws exactly on the layout."""
    wide = [Display(1, "HDMI-2", Rect(0, 0, 5120, 1440), primary=True)]

    def settings(self, **kw):
        return core.Settings(layout="partial", partial_width=3840, partial_workspace=1280,
                             wine_frame=[4, 30, 4, 4], **kw)

    def span(self, s, placed_at):
        from unittest import mock
        said, calls = [], []

        def place(wid, sess, monitors, target, method):
            calls.append(target)
            got = placed_at(target)
            return window.PlaceResult(got == target, "borderless", got, "", Rect(1600, 32, 2451, 1408))
        written = {}
        with TemporaryDirectory() as state, mock.patch.object(core, "STATE_DIR", state), \
                mock.patch.object(core.displays, "current", return_value=self.wide), \
                mock.patch.object(core.window, "find_wow", return_value=7), \
                mock.patch.object(core.helper, "running_in_prefix", return_value=False), \
                mock.patch.object(core.window, "place", side_effect=place), mock.patch.object(core, "destination"), \
                mock.patch.object(core.window, "session", return_value=window.Session("wayland", "GNOME")), \
                mock.patch.object(core, "remember_original"), mock.patch.object(core, "log"), \
                mock.patch.object(core, "warn_display_mode"), \
                mock.patch.object(core, "write", side_effect=lambda s, p: written.setdefault("p", p) and "f"):
            core.span(s, said.append)
        return calls, written.get("p"), said

    def test_window_grows_and_layout_is_exact(self):
        calls, p, _ = self.span(self.settings(), lambda t: t)
        self.assertEqual(calls, [Rect(-4, -30, 3848, 1474)])
        self.assertEqual((p.physical_width, p.physical_height), (3840, 1440))
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (0, 1280))
        self.assertEqual((p.game.x, p.game.width), (1280, 2560))

    def test_desktop_refuses_off_screen(self):
        # The desktop clamps the window to the screen: back to the plain window, title bar visible
        calls, p, said = self.span(self.settings(), lambda t: Rect(max(0, t.x), max(0, t.y), t.width, t.height)
                                   if t.x < 0 else t)
        self.assertEqual(calls, [Rect(-4, -30, 3848, 1474), Rect(0, 0, 3840, 1440)])
        self.assertIsNone(p)
        self.assertIn("Write Layout From Window", said[-1])
        self.assertTrue(any("title bar stays visible" in m for m in said))

    def test_shown_when_asked(self):
        calls, p, _ = self.span(self.settings(hide_wine_frame=False), lambda t: t)
        self.assertEqual(calls, [Rect(0, 0, 3840, 1440)])
        self.assertEqual(p.physical_width, 3832)


class NegativePositions(unittest.TestCase):
    def test_off_screen_position_is_sent(self):
        """A window partly off the left/top of the screen (Wine's title bar hidden) must reach the window manager."""
        from unittest import mock
        sent = []

        class FakeEvent:
            def __init__(self, window, client_type, data):
                fmt, values = data
                from array import array
                array("I", values)              # what python-xlib does: unsigned 32-bit, raises on negatives
                sent.append(values)
        x = window.X11.__new__(window.X11)
        x.protocol = mock.Mock()
        x.protocol.event.ClientMessage = FakeEvent
        x.X = mock.Mock(SubstructureRedirectMask=1, SubstructureNotifyMask=2)
        x.root = mock.Mock()
        x.d = mock.Mock()
        x.window = lambda wid: wid
        x.atom = lambda name: 1
        x.supported = lambda name: True
        x.moveresize(7, Rect(-4, -30, 2408, 1474))
        self.assertEqual(sent[0][1:3], [0xFFFFFFFC, 0xFFFFFFE2])


class NoStateFolder(unittest.TestCase):
    def test_lock_without_a_writable_state_folder(self):
        """The window must still open when the state folder can't be made (it then just doesn't watch)."""
        from unittest import mock
        with mock.patch.object(core, "STATE_DIR", "/proc/no-such-place/offhand-companion"):
            self.assertIsNone(core.single_watcher_lock())


class MissingWindowReason(unittest.TestCase):
    def proc(self, procs):
        import tempfile, os
        root = tempfile.mkdtemp()
        for pid, (cmd, env) in procs.items():
            os.makedirs(os.path.join(root, pid))
            with open(os.path.join(root, pid, "cmdline"), "wb") as f:
                f.write(cmd.replace(" ", "\0").encode())
            with open(os.path.join(root, pid, "environ"), "wb") as f:
                f.write("\0".join(env).encode())
        return root

    def test_reasons(self):
        from offhand_companion import window
        wow = r"Z:\mnt\Games\Battle.net\drive_c\Program Files (x86)\World of Warcraft\_classic_era_\WowClassic.exe"
        self.assertEqual(window.missing_reason(self.proc({"10": ("bash", [])})), window.NOT_RUNNING)
        self.assertIn("Wayland driver", window.missing_reason(self.proc({"11": (wow, ["PROTON_ENABLE_WAYLAND=1"])})))
        other = window.missing_reason(self.proc({"12": (wow, ["PROTON_ENABLE_WAYLAND=0"])}))
        self.assertNotEqual(other, window.NOT_RUNNING)
        self.assertNotIn("Wayland", other)
