"""The span rules and the layout file, checked against the Mac Companion's fixtures (the same four setups,
given here as X11 sees them: pixels, from the top-left, y down)."""
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from offhand_companion import addon, core, displays, topology  # noqa: E402
from offhand_companion.geometry import (Display, PlanError, Rect, js_round, plan, plan_partial,  # noqa: E402
                                       plan_split)

FIXTURES = os.path.join(os.path.dirname(__file__), "fixtures")


def rect_lines(text):
    """The lines that carry numbers: they must match the Mac fixtures exactly."""
    keep = ("physicalWidth", "game = {", "workspace = {")
    return [l.strip() for l in text.replace("\r\n", "\n").split("\n") if l.strip().startswith(keep)]


def fixture(name):
    with open(os.path.join(FIXTURES, name), encoding="utf-8") as f:
        return f.read()


class MatchesMac(unittest.TestCase):
    def check(self, name, displays_, main, work, bar=0):
        p = plan(displays_, main, work, title_bar=bar)
        self.assertEqual(rect_lines(topology.lua(p, "2026-11-13T00:00:00Z")), rect_lines(fixture(name)))

    def test_pair(self):
        ds = [Display(1, "Left", Rect(0, 0, 1920, 1080)), Display(2, "Right", Rect(1920, 0, 1920, 1080))]
        self.check("pair.lua", ds, "Right", "Left")

    def test_stacked_under_title_bar(self):
        ds = [Display(1, "Main", Rect(0, 1440, 1920, 1080)), Display(2, "Top", Rect(200, 0, 2560, 1440))]
        self.check("stacked.lua", ds, "Main", "Top", bar=28)

    def test_portrait_main(self):
        ds = [Display(1, "LG", Rect(0, 0, 2160, 3840)), Display(2, "L28", Rect(2160, 1680, 3840, 2160))]
        self.check("portrait-main.lua", ds, "LG", "L28")

    def test_portrait_workspace_with_bar(self):
        ds = [Display(1, "LG", Rect(0, 0, 2160, 3840)), Display(2, "L28", Rect(2160, 1680, 3840, 2160))]
        self.check("retina-portrait.lua", ds, "L28", "LG", bar=56)


class Rules(unittest.TestCase):
    ds = [Display(1, "A", Rect(0, 0, 1920, 1080)), Display(2, "B", Rect(1920, 0, 1920, 1080))]

    def test_errors(self):
        for main, work, code in (("X", "B", "noMainhand"), ("A", "X", "noWorkspace"), ("A", "A", "sameDisplay")):
            with self.assertRaises(PlanError) as e:
                plan(self.ds, main, work)
            self.assertEqual(e.exception.code, code)
        with self.assertRaises(PlanError) as e:
            plan(self.ds, "A", "B", frame=Rect(0, 0, 1920, 1080))
        self.assertEqual(e.exception.code, "offWindow")

    def test_rounding_half_up(self):
        self.assertEqual(js_round(0.5), 1)
        self.assertEqual(js_round(-0.5), 0)
        self.assertEqual(js_round(2.4999), 2)

    def test_neighbours_meet(self):
        p = plan(self.ds, "B", "A")
        self.assertEqual(p.workspace_rect.x + p.workspace_rect.width, p.game.x)
        self.assertEqual(p.physical_width, 3840)

    def test_gap_noted(self):
        ds = [Display(1, "A", Rect(0, 0, 1920, 1080)), Display(2, "B", Rect(1920, 200, 1920, 1080))]
        p = plan(ds, "A", "B")
        self.assertTrue(p.notes)
        self.assertEqual(p.physical_height, 1280)
        self.assertEqual((p.game.y, p.game.height), (200, 1080))
        self.assertEqual((p.workspace_rect.y, p.workspace_rect.height), (0, 1080))

    def test_real_window_used(self):
        # The window manager kept 4 pixels for a border on each side
        p = plan(self.ds, "B", "A", frame=Rect(4, 0, 3832, 1080))
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (0, 1916))
        self.assertEqual((p.game.x, p.game.width), (1916, 1916))


class SplitUltrawide(unittest.TestCase):
    """One super-ultrawide halved, as the Windows Companion's SPLIT_ULTRAWIDE (workspace width // 2)."""
    wide = [Display(1, "HDMI-2", Rect(0, 0, 5120, 1440), primary=True)]

    def test_game_right_by_default(self):
        p = plan_split(self.wide, "HDMI-2")
        text = topology.lua(p, "2026-11-25T00:00:00Z")
        self.assertIn('mode = "SPLIT_ULTRAWIDE"', text)
        self.assertIn("physicalWidth = 5120, physicalHeight = 1440", text)
        self.assertIn("game = { x = 2560, y = 0, width = 2560, height = 1440 }", text)
        self.assertIn("workspace = { x = 0, y = 0, width = 2560, height = 1440 }", text)
        self.assertIn('selectedDevices = { "LinuxDisplay-HDMI-2" }', text)
        self.assertIn('["workspace"] = { device = "LinuxDisplay-HDMI-2"', text)

    def test_game_left_and_odd_width(self):
        ds = [Display(1, "DP-1", Rect(100, 0, 3441, 1440))]
        p = plan_split(ds, "DP-1", game_on_left=True)
        # Windows: workspace = 3441 // 2 = 1720, game = the rest (1721), game first
        self.assertEqual((p.game.x, p.game.width), (0, 1721))
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (1721, 1720))

    def test_real_window_readback(self):
        p = plan_split(self.wide, "HDMI-2", frame=Rect(0, 32, 5120, 1408))
        self.assertEqual((p.physical_width, p.physical_height), (5120, 1408))
        self.assertEqual(p.game.height, 1408)

    def test_automatic_with_one_display(self):
        s = core.Settings()
        self.assertTrue(core.make_plan(s, self.wide).split)
        two = self.wide + [Display(2, "DP-1", Rect(5120, 0, 1920, 1080))]
        self.assertFalse(core.make_plan(s, two).split)
        s.layout = "split"
        p = core.make_plan(s, two)
        self.assertTrue(p.split and p.mainhand.output == "HDMI-2")
        s.layout = "dual"
        with self.assertRaises(core.Problem):
            core.make_plan(s, self.wide)


class CustomOneDisplay(unittest.TestCase):
    """The Windows Companion's custom one-display layout (partial span)."""
    wide = [Display(1, "HDMI-2", Rect(0, 0, 5120, 1440), primary=True)]

    def test_main_pc_numbers(self):
        # As on the main PC: window 3840 of 5120, workspace 1280 on the left, game 2560 on the right
        p = plan_partial(self.wide, "HDMI-2", 3840, 1280)
        self.assertEqual(p.frame, Rect(0, 0, 3840, 1440))
        text = topology.lua(p, "2026-11-25T00:00:00Z")
        self.assertIn('mode = "SPLIT_ULTRAWIDE"', text)
        self.assertIn("physicalWidth = 3840, physicalHeight = 1440", text)
        self.assertIn("game = { x = 1280, y = 0, width = 2560, height = 1440 }", text)
        self.assertIn("workspace = { x = 0, y = 0, width = 1280, height = 1440 }", text)

    def test_right_edge_game_left(self):
        p = plan_partial(self.wide, "HDMI-2", 4080, 640, edge_right=True, game_on_left=True)
        self.assertEqual(p.frame, Rect(1040, 0, 4080, 1440))
        self.assertEqual((p.game.x, p.game.width), (0, 3440))
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (3440, 640))

    def test_windows_limits(self):
        for width, ws in ((1439, 480), (5121, 1280), (3840, 479), (3840, 2900), (1440, 1440)):
            with self.assertRaises(PlanError):
                plan_partial(self.wide, "HDMI-2", width, ws)

    def test_with_wine_frame(self):
        s = core.Settings(layout="partial", partial_width=3840, partial_workspace=1280, wine_frame=[4, 30, 4, 4])
        inside = core.inside_wine_frame(s, Rect(0, 0, 3840, 1440))
        p = core.make_plan(s, self.wide, frame=inside)
        self.assertEqual((p.physical_width, p.physical_height), (3832, 1406))
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (0, 1276))
        self.assertEqual((p.game.x, p.game.width), (1276, 2556))


class LayoutFile(unittest.TestCase):
    def test_format(self):
        p = plan(Rules.ds, "B", "A")
        text = topology.lua(p, "2026-11-25T00:00:00Z")
        self.assertTrue(text.startswith("-- Generated by Offhand Companion."))
        self.assertNotIn("\n", text.replace("\r\n", ""))
        self.assertIn('mainhandDevice = "LinuxDisplay-B"', text)
        self.assertIn('selectedDevices = { "LinuxDisplay-B", "LinuxDisplay-A" }', text)
        self.assertIn('companionPlatform = "Linux"', text)
        self.assertIn('companionVersion = "2.1.9-beta.11"', text)
        from offhand_companion import __version__
        self.assertIn('platformVersion = "%s"' % __version__, text)
        self.assertIn('["workspace"] = { device = "LinuxDisplay-A", identity = "A #1" }', text)
        self.assertTrue(text.endswith("}\r\n"))

    def test_bridge_contract_version(self):
        self.assertTrue(topology.looks_like_release(topology.APP_VERSION))
        self.assertTrue(topology.looks_like_release("2.1.9-beta.4"))

    def test_lua_string(self):
        self.assertEqual(topology.lua_string('a"b\\c'), '"a\\"b\\\\c"')

    def test_atomic_write_and_restore(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "Core", "CompanionTopology.lua")
            topology.write_atomic(path, "x")
            topology.write_atomic(path, topology.INERT)
            with open(path, "rb") as f:
                self.assertEqual(f.read(), topology.INERT.encode())
            self.assertEqual(os.listdir(os.path.dirname(path)), ["CompanionTopology.lua"])

    def test_inert_matches_packaged_shape(self):
        self.assertTrue(topology.INERT.endswith("OffhandCompanionTopology = nil\r\n"))
        self.assertEqual(topology.INERT.count("\r\n"), 4)


class Displays(unittest.TestCase):
    def test_query(self):
        text = ("Screen 0: minimum 8 x 8, current 4919 x 2160, maximum 32767 x 32767\n"
                "DP-1 connected primary 3840x2160+1079+0 (normal left inverted right x axis y axis) 697mm x 392mm\n"
                "   3840x2160     60.00*+\n"
                "HDMI-1 connected 1080x1920+0+240 left (normal left inverted right x axis y axis) 527mm x 296mm\n"
                "DP-2 disconnected (normal left inverted right x axis y axis)\n"
                "HDMI-2 connected (normal left inverted right x axis y axis)\n")
        ds = displays.parse_query(text)
        self.assertEqual([d.output for d in ds], ["DP-1", "HDMI-1"])
        self.assertTrue(ds[0].primary)
        self.assertEqual(ds[1].frame, Rect(0, 240, 1080, 1920))
        self.assertTrue(ds[1].is_portrait)

    def test_monitors(self):
        text = ("Monitors: 2\n"
                " 0: +*DP-1 2560/597x1440/336+1280+0  DP-1\n"
                " 1: +HDMI-A-1 1280/338x1024/270+0+416  HDMI-A-1\n")
        ds = displays.parse_monitors(text)
        self.assertEqual(ds[0].frame, Rect(1280, 0, 2560, 1440))
        self.assertEqual(ds[1].output, "HDMI-A-1")
        self.assertTrue(ds[0].primary and not ds[1].primary)

    def test_edid_name(self):
        block = bytearray(128)
        block[54:59] = b"\x00\x00\x00\xfc\x00"
        block[59:72] = b"LG ULTRAGEAR\n"
        self.assertEqual(displays._edid_name(block.hex()), "LG ULTRAGEAR")


class Addon(unittest.TestCase):
    def test_lutris_prefix_on_another_drive(self):
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as drive:
            game = os.path.join(drive, "Games", "battlenet", "drive_c", "Program Files (x86)", "World of Warcraft",
                                "_forever_")
            os.makedirs(game)
            conf = os.path.join(home, ".var/app/net.lutris.Lutris/config/lutris/games")
            os.makedirs(conf)
            with open(os.path.join(conf, "world-of-warcraft-forever-1764000000.yml"), "w") as f:
                f.write("game:\n  arch: win64\n  exe: drive_c/Program Files (x86)/Battle.net/Battle.net.exe\n"
                        "  prefix: %s\n" % os.path.join(drive, "Games", "battlenet"))
            self.assertEqual(addon.candidate_folders(home), [game])

    def test_toc(self):
        s = addon.status_from_toc("## Version: 2.1.5\n## X-Offhand-Release: beta.42\n"
                                  "## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Companion-Min-Version: 2.1.2-beta.19\n## X-Offhand-Topology-Schemas: 1, 2\n## X-Offhand-Max-Workspaces: 4\n", True)
        self.assertEqual((s.version, s.release, s.schemas, s.max_workspaces), ("2.1.5", "beta.42", [1, 2], 4))
        self.assertTrue(s.supports_dual_display)
        self.assertFalse(addon.status_from_toc(None, False).installed)
        self.assertFalse(addon.status_from_toc("## X-Offhand-Topology-Schemas: 2\n", True).supports_dual_display)

    def test_display_mode(self):
        with tempfile.TemporaryDirectory() as wow:
            os.makedirs(os.path.join(wow, "WTF"))
            cfg = os.path.join(wow, "WTF", "Config.wtf")
            with open(cfg, "w") as f:
                f.write('SET gxApi "D3D11"\r\nSET GxWindowedResolution "5045x1374"\r\nSET GxMaximize "0"\r\n')
            gx = addon.wow_display_settings(wow)
            self.assertEqual(gx["gxwindowedresolution"], "5045x1374")
            self.assertIsNone(addon.display_mode_problem(gx))
            with open(cfg, "w") as f:
                f.write('SET GxMaximize "1"\r\n')
            self.assertIn("plain Windowed", addon.display_mode_problem(addon.wow_display_settings(wow)))
            with open(cfg, "w") as f:
                f.write('SET gxWindow "0"\r\n')
            self.assertIn("exclusive", addon.display_mode_problem(addon.wow_display_settings(wow)))
            self.assertIsNone(addon.display_mode_problem({}))

    def test_wine_frame(self):
        # The real report: window 5120x1440, WoW 5112x1406 (a 4 pixel border, a 30 pixel title bar)
        frame = core.frame_from_report(Rect(0, 0, 5120, 1440), 5112, 1406)
        self.assertEqual(frame, [4, 30, 4, 4])
        s = core.Settings(wine_frame=frame)
        inside = core.inside_wine_frame(s, Rect(0, 0, 5120, 1440))
        self.assertEqual(inside, Rect(4, 30, 5112, 1406))
        wide = [Display(1, "HDMI-2", Rect(0, 0, 5120, 1440), primary=True)]
        p = core.make_plan(s, wide, frame=inside)
        self.assertEqual((p.physical_width, p.physical_height), (5112, 1406))
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (0, 2556))
        self.assertEqual((p.game.x, p.game.width, p.game.height), (2556, 2556, 1406))
        with self.assertRaises(core.Problem):
            core.frame_from_report(Rect(0, 0, 5120, 1440), 5200, 1440)

    def test_lutris_library_and_custom_folder(self):
        import sqlite3
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as drive:
            prefix = os.path.join(drive, "Games", "battlenet")
            game = os.path.join(prefix, "drive_c", "Games", "Blizzard", "World of Warcraft", "_forever_")
            os.makedirs(game)
            db = os.path.join(home, ".var/app/net.lutris.Lutris/data/lutris")
            os.makedirs(db)
            con = sqlite3.connect(os.path.join(db, "pga.db"))
            con.execute("CREATE TABLE games (id INTEGER, slug TEXT, directory TEXT)")
            con.execute("INSERT INTO games VALUES (1, 'battlenet', ?)", (prefix,))
            con.commit()
            con.close()
            self.assertEqual(addon.candidate_folders(home), [game])

    def test_finds_faugus_prefixes(self):
        """Faugus Launcher (UMU): its default ~/Faugus/<game>, and a prefix the player put elsewhere, read from
        Faugus's own game list (the Flatpak's too) and its default prefix folder setting."""
        import json
        with tempfile.TemporaryDirectory() as home, tempfile.TemporaryDirectory() as drive:
            plain = os.path.join(home, "Faugus", "battlenet", "drive_c", "Program Files (x86)", "World of Warcraft", "_forever_")
            custom = os.path.join(drive, "Games", "wow-prefix", "drive_c", "Program Files (x86)", "World of Warcraft", "_forever_")
            elsewhere = os.path.join(drive, "Prefixes", "bnet", "drive_c", "Program Files (x86)", "World of Warcraft", "_forever_")
            for g in (plain, custom, elsewhere):
                os.makedirs(g)
            config = os.path.join(home, ".var/app/io.github.Faugus.faugus-launcher/config/faugus-launcher")
            os.makedirs(config)
            with open(os.path.join(config, "games.json"), "w") as f:
                json.dump([{"title": "Battle.net", "prefix": os.path.join(drive, "Games", "wow-prefix")},
                           {"title": "broken"}, "not a game"], f)
            with open(os.path.join(config, "config.ini"), "w") as f:
                f.write("close-onlaunch=False\ndefault-prefix=%s\n" % os.path.join(drive, "Prefixes"))
            self.assertEqual(sorted(addon.candidate_folders(home)), sorted([plain, custom, elsewhere]))

    def test_finds_prefixes(self):
        with tempfile.TemporaryDirectory() as home:
            wanted = [
                ".wine/drive_c/Program Files (x86)/World of Warcraft/_forever_",
                "Games/battlenet/drive_c/Program Files (x86)/World of Warcraft/_forever_",
                ".local/share/Steam/steamapps/compatdata/123/pfx/drive_c/Program Files (x86)/World of Warcraft/_forever_",
                ".var/app/com.usebottles.bottles/data/bottles/bottles/WoW/drive_c/Program Files (x86)/World of Warcraft/_forever_",
                # Project Ascension (Conquest of Azeroth) from its Lutris installer
                "Games/ascension-wow/drive_c/Program Files/Ascension Launcher/resources/ascension-live",
            ]
            for w in wanted:
                os.makedirs(os.path.join(home, w))
            wanted.append(".wine/drive_c/Program Files (x86)/World of Warcraft/_retail_")
            os.makedirs(os.path.join(home, wanted[-1]))
            found = addon.candidate_folders(home)
            self.assertEqual(sorted(map(os.path.normpath, found)), sorted(os.path.normpath(os.path.join(home, w)) for w in wanted))


if __name__ == "__main__":
    unittest.main()


class Areas(unittest.TestCase):
    """What the pictures colour: game, workspace, free desktop, other displays."""

    def test_dual(self):
        ds = [Display(1, "A", Rect(0, 0, 1920, 1080)), Display(2, "B", Rect(1920, 0, 1920, 1080), primary=True),
              Display(3, "C", Rect(3840, 0, 1280, 1024))]
        kinds = [(k, d.output) for _, k, d in core.layout_areas(core.Settings(mainhand="B", workspace="A",
                                                                              layout="dual"), ds)]
        self.assertEqual(kinds, [("workspace", "A"), ("game", "B"), ("other", "C")])

    def test_custom_leaves_free_desktop(self):
        ds = [Display(1, "W", Rect(0, 0, 5120, 1440))]
        s = core.Settings(layout="partial", partial_width=3840, partial_workspace=1280, partial_edge="left")
        areas = {k: r for r, k, _ in core.layout_areas(s, ds)}
        self.assertEqual(areas["free"], Rect(3840, 0, 1280, 1440))
        self.assertEqual(areas["workspace"], Rect(0, 0, 1280, 1440))
        self.assertEqual(areas["game"], Rect(1280, 0, 2560, 1440))

    def test_split(self):
        ds = [Display(1, "W", Rect(0, 0, 5120, 1440))]
        kinds = sorted(k for _, k, _ in core.layout_areas(core.Settings(layout="split"), ds))
        self.assertEqual(kinds, ["game", "workspace"])

    def test_start_delay_limits(self):
        self.assertEqual(core.start_delay(core.Settings(start_delay=90)), 60)
        self.assertEqual(core.start_delay(core.Settings(start_delay=-3)), 0)
        self.assertEqual(core.start_delay(core.Settings(start_delay="x")), core.START_DELAY)


class PlacementNote(unittest.TestCase):
    """When full screen can't be used, the window says so instead of the choice silently doing nothing."""
    wide = [Display(1, "W", Rect(0, 0, 5120, 1440))]

    def test_notes(self):
        self.assertIn("custom layout", core.placement_note(core.Settings(layout="partial", method="fullscreen"),
                                                           self.wide))
        self.assertIn("title bar", core.placement_note(core.Settings(layout="split", method="auto",
                                                                     wine_frame=[4, 30, 4, 4]), self.wide))
        self.assertEqual(core.placement_note(core.Settings(layout="split", method="fullscreen"), self.wide), "")
        self.assertEqual(core.placement_note(core.Settings(layout="partial", method="borderless"), self.wide), "")
        # A custom layout as wide as the display can go full screen
        self.assertEqual(core.placement_note(core.Settings(layout="partial", partial_width=5120,
                                                           partial_workspace=1280, method="auto"), self.wide), "")


class FullWidthCustom(unittest.TestCase):
    def test_full_width_custom_covers_the_whole_display(self):
        """Workspace 1280 and game 3840 over all of a 5120 display: the window is the display (full screen)."""
        wide = [Display(1, "HDMI-2", Rect(0, 0, 5120, 1440), primary=True)]
        p = plan_partial(wide, "HDMI-2", 5120, 1280)
        self.assertEqual(p.frame, wide[0].frame)
        self.assertEqual((p.workspace_rect.x, p.workspace_rect.width), (0, 1280))
        self.assertEqual((p.game.x, p.game.width, p.game.height), (1280, 3840, 1440))
        self.assertEqual(p.physical_width, 5120)
