"""The frame helper's install: Wine's startup list in user.reg, copying, removing, and refusing while Wine runs."""
import os
import shutil
import sys
import tempfile
import unittest
from unittest import mock

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from offhand_companion import core, helper  # noqa: E402

# As Wine writes user.reg (a shortened real one: keys with doubled backslashes, a timestamp, #time lines)
REG = (
    "WINE REGISTRY Version 2\n"
    ";; All keys relative to \\\\User\\\\S-1-5-21-0-0-0-1000\n"
    "\n#arch=win64\n"
    "\n[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Run] 1795427212\n"
    "#time=1dd7b2f91807eea\n"
    "\n[Software\\\\Wine\\\\X11 Driver] 1795427212\n"
    "#time=1dd7b2f91807eea\n"
    '"KeyboardLayoutList"=str(7):"United States keyboard layout\\0"\n'
)
LINE = '"OffhandCompanionFrameHelper"="C:\\\\OffhandCompanion\\\\offhand-frame.exe"\n'
QUIET = ["/usr/bin/python3 -m offhand_companion", "bash"]          # no Windows program running


class StartupList(unittest.TestCase):
    def test_added_inside_the_existing_run_section_after_its_time_line(self):
        out = helper.with_startup(REG)
        self.assertIn("#time=1dd7b2f91807eea\n" + LINE + "\n[Software\\\\Wine\\\\X11 Driver]", out)
        self.assertTrue(helper.in_startup(out))
        self.assertEqual(out.count(LINE), 1)
        self.assertEqual(helper.with_startup(out), out)                # twice changes nothing

    def test_section_made_when_wine_has_none(self):
        reg = REG.replace("[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Run] 1795427212\n"
                          "#time=1dd7b2f91807eea\n", "")
        out = helper.with_startup(reg, now=1800000000)
        self.assertTrue(out.endswith("\n[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Run] 1800000000\n" + LINE))
        self.assertTrue(helper.in_startup(out))

    def test_a_line_in_another_section_doesnt_count(self):
        reg = REG + "\n[Software\\\\Other] 1\n" + LINE
        self.assertFalse(helper.in_startup(reg))

    def test_removed_leaving_everything_else_exactly(self):
        self.assertEqual(helper.without_startup(helper.with_startup(REG)), REG)
        self.assertEqual(helper.without_startup(REG), REG)


class Install(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.prefix = os.path.join(self.tmp, "battlenet")
        self.wow = os.path.join(self.prefix, "drive_c", "Program Files (x86)", "World of Warcraft", "_forever_")
        os.makedirs(self.wow)
        with open(os.path.join(self.prefix, "user.reg"), "w", newline="") as f:
            f.write(REG)
        self.exe = os.path.join(self.tmp, "offhand-frame.exe")
        with open(self.exe, "wb") as f:
            f.write(b"MZ helper")
        self.bundled = mock.patch.object(helper, "bundled", return_value=self.exe)
        self.bundled.start()

    def tearDown(self):
        self.bundled.stop()
        shutil.rmtree(self.tmp)

    def reg(self):
        with open(os.path.join(self.prefix, "user.reg"), newline="") as f:
            return f.read()

    def test_prefix_is_the_folder_holding_drive_c(self):
        self.assertEqual(helper.prefix_of(self.wow), self.prefix)
        self.assertIsNone(helper.prefix_of(os.path.join(self.tmp, "elsewhere")))
        self.assertIsNone(helper.prefix_of(""))

    def test_install_copies_only_and_remove_takes_it_out(self):
        msg = helper.install(self.prefix)
        exe = os.path.join(self.prefix, "drive_c", "OffhandCompanion", "offhand-frame.exe")
        self.assertIn(exe, msg)
        self.assertTrue(os.path.isfile(exe))
        self.assertEqual(self.reg(), REG)                             # Wine's settings untouched
        st = helper.status(self.prefix, cmdlines=QUIET)
        self.assertTrue(st["installed"] and not st["startup"] and not st["running"])
        helper.install(self.prefix)                                   # again: just updated
        helper.remove(self.prefix, cmdlines=QUIET + ["C:\\Battle.net\\Battle.net.exe"])   # file only: fine while Wine runs
        self.assertFalse(os.path.exists(os.path.join(self.prefix, "drive_c", "OffhandCompanion")))
        self.assertIn("wasn't installed", helper.remove(self.prefix, cmdlines=QUIET))

    def test_remove_takes_060s_startup_line_out_only_while_wine_is_stopped(self):
        with open(os.path.join(self.prefix, "user.reg"), "w", newline="") as f:
            f.write(helper.with_startup(REG))
        for running in (["C:\\Program Files (x86)\\Battle.net\\Battle.net.exe --foo"],
                        ["/usr/bin/wineserver"], ["C:\\windows\\system32\\services.exe"]):
            with self.assertRaises(helper.HelperProblem) as e:
                helper.remove(self.prefix, cmdlines=QUIET + running)
            self.assertIn("Close WoW, Battle.net", str(e.exception))
        self.assertTrue(helper.in_startup(self.reg()))
        msg = helper.remove(self.prefix, cmdlines=QUIET)
        self.assertIn("taken out of Wine's startup list", msg)
        self.assertEqual(self.reg(), REG)
        backups = [n for n in os.listdir(self.prefix) if n.startswith("user.reg.offhand-backup-")]
        self.assertEqual(len(backups), 1)

    def lutris(self, body):
        games = os.path.join(self.tmp, "home", ".var", "app", "net.lutris.Lutris", "data", "lutris", "games")
        os.makedirs(games, exist_ok=True)
        with open(os.path.join(games, "battlenet-123.yml"), "w") as f:
            f.write(body)
        return os.path.join(self.tmp, "home")

    def test_lutris_steps_from_the_games_own_settings(self):
        home = self.lutris("game:\n  args: --exec=\"launch WoW\"\n  exe: %s/drive_c/Program Files (x86)/Battle.net/"
                           "Battle.net Launcher.exe\n  prefix: %s\nwine:\n  version: ge-proton\n"
                           % (self.prefix, self.prefix))
        steps = "\n".join(helper.lutris_steps(self.prefix, home))
        self.assertIn("Executable: " + os.path.join(self.prefix, "drive_c", "OffhandCompanion", "offhand-frame.exe"),
                      steps)
        self.assertIn("Arguments:  --launch 'C:\\Program Files (x86)\\Battle.net\\Battle.net Launcher.exe' "
                      "--exec=\"launch WoW\"", steps)
        self.assertIn("To undo: Executable back to " + self.prefix + "/drive_c/Program Files (x86)/Battle.net/", steps)

    def test_lutris_steps_without_a_lutris_game_use_battlenets_usual_place(self):
        steps = "\n".join(helper.lutris_steps(self.prefix, os.path.join(self.tmp, "nohome")))
        self.assertIn("--launch 'C:\\Program Files (x86)\\Battle.net\\Battle.net Launcher.exe'", steps)

    def test_one_click_lutris_setup_and_undo(self):
        body = ("game:\n  args: --exec=\"launch WoW\"\n  exe: %s/drive_c/Program Files (x86)/Battle.net/"
                "Battle.net Launcher.exe\n  prefix: %s\nsystem:\n  env: {}\nwine:\n  version: ge-proton\n"
                % (self.prefix, self.prefix))
        home = self.lutris(body)
        with self.assertRaises(helper.HelperProblem):
            helper.lutris_setup(self.prefix, home, cmdlines=["/usr/bin/python3 /app/bin/lutris"])
        self.assertIn("now starts the game through", helper.lutris_setup(self.prefix, home, cmdlines=QUIET))
        game = helper.lutris_game(self.prefix, home)
        self.assertEqual(game["exe"], os.path.join(self.prefix, "drive_c", "OffhandCompanion", "offhand-frame.exe"))
        self.assertEqual(game["args"], "--launch 'C:\\Program Files (x86)\\Battle.net\\Battle.net Launcher.exe' "
                                       "--exec=\"launch WoW\"")
        self.assertIn("already", helper.lutris_setup(self.prefix, home, cmdlines=QUIET))
        self.assertIn("directly again", helper.lutris_undo(self.prefix, home, cmdlines=QUIET))
        game = helper.lutris_game(self.prefix, home)
        self.assertEqual(game["exe"], self.prefix + "/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe")
        self.assertEqual(game["args"], '--exec="launch WoW"')
        with open(game["file"]) as f:
            text = f.read()
        self.assertIn("system:\n  env: {}\nwine:\n  version: ge-proton\n", text)     # the rest kept

    def test_undo_without_arguments_takes_the_line_out(self):
        home = self.lutris("game:\n  exe: %s/drive_c/Program Files (x86)/Battle.net/Battle.net Launcher.exe\n"
                           "  prefix: %s\n" % (self.prefix, self.prefix))
        helper.lutris_setup(self.prefix, home, cmdlines=QUIET)
        helper.lutris_undo(self.prefix, home, cmdlines=QUIET)
        with open(helper.lutris_game(self.prefix, home)["file"]) as f:
            self.assertNotIn("args:", f.read())

    def test_lutris_already_starting_the_helper(self):
        home = self.lutris("game:\n  exe: %s/drive_c/OffhandCompanion/offhand-frame.exe\n  prefix: '%s'\n"
                           % (self.prefix, self.prefix))
        self.assertIn("already starts", helper.lutris_steps(self.prefix, home)[0])

    def test_running_is_the_program_itself_not_a_mention(self):
        self.assertTrue(helper.running(["C:\\OffhandCompanion\\offhand-frame.exe "]))
        self.assertFalse(helper.running(["grep offhand-frame.exe /tmp/x", "less helper/offhand-frame.c"]))

    def test_no_helper_in_this_build(self):
        with mock.patch.object(helper, "bundled", return_value=None):
            with self.assertRaises(helper.HelperProblem):
                helper.install(self.prefix)


class HelperPlacement(unittest.TestCase):
    """GNOME won't resize a frameless Wine window from outside: the running helper does it from inside Wine."""
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.prefix = os.path.join(self.tmp, "battlenet")
        self.wow = os.path.join(self.prefix, "drive_c", "Program Files (x86)", "World of Warcraft", "_forever_")
        os.makedirs(self.wow)
        os.makedirs(os.path.join(self.prefix, "drive_c", "OffhandCompanion"))
        open(os.path.join(self.prefix, "user.reg"), "w").close()
        self.s = core.Settings(wow_folder=self.wow)
        self.ds = [core.Display(1, "HDMI-2", core.Rect(0, 0, 5120, 1440), primary=True)]
        self.target = core.Rect(0, 0, 3840, 1440)
        self.stuck = core.window.PlaceResult(False, "borderless", core.Rect(0, 0, 3832, 1374), "kept", None)

    def tearDown(self):
        shutil.rmtree(self.tmp)

    def place_text(self):
        with open(helper.place_file(self.prefix)) as f:
            return f.read()

    def test_the_helper_sizes_the_window_the_desktop_wouldnt(self):
        with mock.patch.object(helper, "running_in_prefix", return_value=True), \
                mock.patch.object(core.window, "geometry", return_value=self.target):
            r = core._through_helper(self.s, 7, self.ds, self.target, self.stuck)
        self.assertTrue(r.ok)
        self.assertEqual(r.content, self.target)
        self.assertEqual(r.method, "the frame helper")
        self.assertEqual(self.place_text(), "0 0 3840 1440\n")

    def test_wine_counts_from_the_primary_display(self):
        ds = [core.Display(1, "DP-1", core.Rect(0, 0, 1920, 1080)),
              core.Display(2, "DP-2", core.Rect(1920, 0, 2560, 1440), primary=True)]
        with mock.patch.object(helper, "running_in_prefix", return_value=True), \
                mock.patch.object(core.window, "geometry", return_value=core.Rect(0, 0, 4480, 1440)):
            core._through_helper(self.s, 7, ds, core.Rect(0, 0, 4480, 1440), self.stuck)
        self.assertEqual(self.place_text(), "-1920 0 4480 1440\n")

    def test_no_helper_running_leaves_the_result_as_it_was(self):
        with mock.patch.object(helper, "running_in_prefix", return_value=False):
            self.assertIs(core._through_helper(self.s, 7, self.ds, self.target, self.stuck), self.stuck)
        self.assertFalse(os.path.exists(helper.place_file(self.prefix)))

    def test_a_placement_that_worked_clears_an_old_request(self):
        helper.set_place(self.prefix, 1, 2, 3, 4)
        ok = core.window.PlaceResult(True, "fullscreen", self.target, "", None)
        self.assertIs(core._through_helper(self.s, 7, self.ds, self.target, ok), ok)
        self.assertFalse(os.path.exists(helper.place_file(self.prefix)))


class Gnome(unittest.TestCase):
    def test_extension_state(self):
        from offhand_companion import gnome
        self.assertTrue(gnome.extension_on("Hide Top Bar\n  UUID: x\n  State: ACTIVE\n"))
        self.assertTrue(gnome.extension_on("  Enabled: Yes\n  State: ACTIVE"))
        self.assertFalse(gnome.extension_on("  Enabled: No\n  State: INACTIVE\n"))
        self.assertFalse(gnome.extension_on("  State: DISABLED\n"))


class Placement(unittest.TestCase):
    def test_no_frame_allowed_for_while_the_helper_runs(self):
        s = core.Settings(wow_folder="/wine/drive_c/game", wine_frame=[4, 30, 4, 4])
        with mock.patch.object(helper, "running_in_prefix", return_value=True):
            self.assertEqual(core.without_frame_if_helper(s).wine_frame, [0, 0, 0, 0])
        with mock.patch.object(helper, "running_in_prefix", return_value=False):
            self.assertEqual(core.without_frame_if_helper(s).wine_frame, [4, 30, 4, 4])
        self.assertEqual(s.wine_frame, [4, 30, 4, 4])                 # the saved settings aren't changed


if __name__ == "__main__":
    unittest.main()
