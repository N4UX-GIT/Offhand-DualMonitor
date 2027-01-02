"""Windows Beta 11 shared behavior, using disposable fixtures and no real game."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from offhand_companion import addon, clipping, core, forever, session_state, topology, window
from offhand_companion.geometry import Display, PlanError, Rect
from isolated_home import setUpModule, tearDownModule  # noqa: F401


class Setup(unittest.TestCase):
    screens = [Display(1, "top", Rect(0, -1440, 3440, 1440)),
               Display(2, "main", Rect(0, 0, 3440, 1440), primary=True),
               Display(3, "side", Rect(-1440, -1120, 1440, 2560))]

    @patch.object(window.time, "sleep")
    @patch.object(window, "X11")
    @patch.object(window, "_settle")
    def test_unspan_recovers_from_late_maximize(self, settle, connection, _):
        target = Rect(1281, 20, 800, 600)
        settle.side_effect = [Rect(1, 20, 3840, 1440), target]
        self.assertEqual(window.unspan(7, target), target)
        x = connection.return_value.__enter__.return_value
        x.state.assert_any_call(7, False, "MAXIMIZED_VERT", "MAXIMIZED_HORZ")
        self.assertEqual(x.moveresize.call_count, 2)
        x.reset_mock()
        settle.side_effect = [None]
        self.assertIsNone(window.unspan(7, target))
        x.moveresize.assert_called_once_with(7, target)

    @patch.object(core, "remote_session", return_value=False)
    def test_gamepad_aim_both_sides_stacked_and_portrait(self, _):
        ds = self.screens + [Display(4, "right", Rect(3440, 0, 3440, 1440))]
        for main, other in (("main", "right"), ("right", "main"), ("main", "top"),
                            ("top", "main"), ("main", "side")):
            s = core.Settings(mainhand=main, workspace=other, controller_aim=True, wow_folder="/games/_forever_")
            p = core.preview(s, ds)
            self.assertTrue(p.controller_aim)
            self.assertIn("controllerAimActive = true", topology.lua(p, ""))
            game = p.mainhand.frame
            self.assertEqual(p.frame.x + .5*p.frame.width, game.x + .5*game.width)
            self.assertAlmostEqual(p.frame.y + .4*p.frame.height, game.y + .4*game.height, delta=.5)
            self.assertEqual(clipping.rectangles(p, p.frame),
                             [(d.frame.x-p.frame.x, d.frame.y-p.frame.y, d.frame.width, d.frame.height)
                              for d in p.displays])
        s.wow_folder = "/games/_retail_"
        self.assertFalse(core.preview(s, ds).controller_aim)
        s.wow_folder = "/games/_forever_"
        s.layout = "split"
        self.assertFalse(core.preview(s, ds).controller_aim)
        s.layout = "dual"
        with self.assertRaises(PlanError):
            core.preview(s, [self.screens[1], Display(3, "side", Rect(17000, 0, 1200, 800))])
        with self.assertRaises(core.Problem):
            core.make_plan(s, ds, frame=Rect(0, 0, 3440, 1440))

    def test_swap_round_trip_preserves_selected_pair_and_custom_plans(self):
        s = core.Settings(mainhand="main", workspace="side", profiles={"mine": {}})
        other = core.swapped_settings(s, self.screens)
        self.assertEqual((other.mainhand, other.workspace), ("side", "main"))
        self.assertEqual(core.swapped_settings(other, self.screens), s)
        self.assertEqual(core.workspace_draft(other, self.screens)["game"], ["side", 0, 0, 1440, 2560])
        self.assertEqual(s.profiles, {"mine": {}})
        with self.assertRaises(core.Problem):
            core.swapped_settings(s, self.screens[:2])
        s.layout = "regions"
        with self.assertRaises(core.Problem):
            core.swapped_settings(s, self.screens)

    def test_partial_and_split_keep_dimensions_and_desktop_edge(self):
        for layout in ("split", "partial"):
            s = core.Settings(layout=layout, mainhand="main", partial_width=3000,
                              partial_workspace=1000, partial_edge="right")
            other = core.swapped_settings(s, self.screens)
            self.assertTrue(other.game_on_left)
            self.assertEqual(core.swapped_settings(other, self.screens), s)
            before, after = [core.preview(choice, self.screens) for choice in (s, other)]
            self.assertEqual(before.frame, after.frame)
            self.assertEqual(before.game.width, after.game.width)
            self.assertEqual(after.game.x, 0)
            if layout == "partial":
                self.assertEqual(core.workspace_draft(other, self.screens)["game"], ["main", 440, 0, 2000, 1440])

    @patch.object(core, "remote_session", return_value=False)
    def test_aim_hint_only_on_supported_forever_spans(self, remote):
        s = core.Settings(mainhand="main", workspace="side", wow_folder="/games/_forever_")
        ordinary = core.preview(s, self.screens)
        self.assertIn("controllerAimActive = false", topology.lua(ordinary, ""))
        s.controller_aim = True
        aligned = core.preview(s, self.screens)
        self.assertNotEqual(session_state.signature(ordinary), session_state.signature(aligned))
        remote.return_value = True
        disabled = core.preview(s, self.screens)
        self.assertNotIn("controllerAimActive", topology.lua(disabled, ""))
        self.assertEqual(session_state.signature(ordinary), session_state.signature(disabled))
        remote.return_value = False
        s.wow_folder = "/games/_retail_"
        self.assertNotIn("controllerAimActive", topology.lua(core.preview(s, self.screens), ""))

    def test_existing_confirmations_only_match_the_same_layout(self):
        s = core.Settings(mainhand="main", workspace="side")
        p = core.preview(s, self.screens)
        legacy = topology.lua(p, "").replace('platformVersion = "' + topology.__version__ + '"',
                                            'platformVersion = "0.9.0"').replace(addon.BRIDGE_VERSION, "2.1.9-beta.4")
        key = legacy + str(p.frame)
        self.assertEqual(session_state.signature(p), key)
        self.assertNotEqual(session_state.signature(core.preview(core.swapped_settings(s, self.screens),
                                                                 self.screens)), key)

    @unittest.skipUnless(os.getenv("OFFHAND_ADDON_ROOT"), "requires the paired addon")
    def test_bridge_matches_current_addon(self):
        path = Path(os.environ["OFFHAND_ADDON_ROOT"]) / "Offhand_Forever.toc"
        content = path.read_text(encoding="utf-8-sig")
        m = addon.metadata(content)
        self.assertEqual(addon.BRIDGE_VERSION, m["X-Offhand-Companion-Version"] + "-" +
                         m["X-Offhand-Companion-Release"])
        self.assertTrue(addon.status_from_toc(content, True).supports_dual_display)


class Restart(unittest.TestCase):
    def setUp(self):
        self.old = dict(pid=123, window=999, start="10", boot="boot", display=":0")
        self.new = dict(self.old, pid=234, start="11")
        self.folder = os.path.realpath("/games/_forever_")
        self.s = core.Settings(wow_folder=self.folder, selected_client=self.old)
        def mock(obj, key, value):
            p = patch.object(obj, key, return_value=value)
            self.addCleanup(p.stop)
            return p.start()
        self.ids = mock(window, "wow_windows", [999])
        self.identity = mock(window, "client_identity", self.new)
        self.viewable = mock(window, "_with_x", True)
        self.actual = mock(session_state, "client_folder", self.folder)
        self.alive = mock(os, "kill", None)
        self.alive.side_effect = ProcessLookupError

    def test_new_pid_same_xid_restarts_delay_and_manual_does_not_span(self):
        now = [0]
        spans = []
        w = core.Watcher(lambda: self.s, say=lambda _: None, clock=lambda: now[0],
                         read_displays=lambda: Setup.screens, do_span=spans.append)
        with patch.object(window, "shared_connection"), patch.object(w, "observe_coverage"):
            self.s.auto_span = True
            self.identity.return_value = self.old
            w.tick()
            now[0] = 14
            self.identity.return_value = self.new
            w.tick()
            self.assertEqual(self.s.selected_client, self.new)
            now[0] = 15
            w.tick()
            self.assertFalse(spans)
            now[0] = 29
            w.tick()
            self.assertEqual(len(spans), 1)
            self.s.auto_span = False
            self.s.selected_client = self.old
            now[0] = 90
            w.tick()
            self.assertEqual(self.s.selected_client, self.new)
            self.assertEqual(len(spans), 1)

    def test_ambiguous_replacements_stay_unselected(self):
        def rejected():
            self.assertIsNone(session_state.forever_restart(self.old, self.folder))
        self.alive.side_effect = None
        rejected()
        self.alive.side_effect = PermissionError
        rejected()
        self.alive.side_effect = ProcessLookupError
        self.ids.return_value = [999, 1000]
        rejected()
        self.ids.return_value = [999]
        self.viewable.return_value = False
        rejected()
        self.viewable.return_value = True
        self.actual.return_value = ""
        rejected()
        self.actual.return_value = self.folder + "-other"
        rejected()
        self.actual.return_value = self.folder
        for mismatch in ({"pid": 123}, {"boot": "other"}, {"start": "9"}, {"display": ":1"}):
            self.identity.return_value = dict(self.new, **mismatch)
            rejected()
        self.identity.return_value = self.new
        self.assertIsNone(session_state.forever_restart(self.old, "/games/_retail_"))
        self.assertEqual(session_state.forever_restart(self.old, self.folder), self.new)


class SavedLayouts(unittest.TestCase):
    def test_only_named_tables_once_and_in_either_order(self):
        for valid in ("OffhandCharDB={}", "OffhandLayoutDB={}; OffhandCharDB={}",
                      "OffhandCharDB={}\nOffhandLayoutDB={}"):
            self.assertIn("OffhandCharDB", forever.literal_table(valid, "OffhandCharDB"))
        for invalid in ("OffhandLayoutDB={}", "OffhandCharDB={} Other={}", "OffhandCharDB={} OffhandCharDB={}",
                        "OffhandCharDB={} OffhandLayoutDB=run()", "OffhandCharDB={} OffhandLayoutDB={} OffhandLayoutDB={}"):
            with self.assertRaises(ValueError):
                forever.literal_table(invalid, "OffhandCharDB")

    @unittest.skipUnless(shutil.which("lua"), "requires Lua")
    def test_guid_recovery_with_real_lua(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(forever, "game_running", return_value=False):
            root = Path(tmp) / "_forever_"
            account = root / "WTF/Account/Test"
            (account / "SavedVariables").mkdir(parents=True)
            (account / "SavedVariables/Offhand.lua").write_text("OffhandDB={}")
            folder = root / "Interface/AddOns/Offhand/Core"
            folder.mkdir(parents=True)
            for i, (guid, owner) in enumerate([("one", "one"), ("two", "one"), ("dup", "dup"), ("dup", "dup")]):
                char = account / "Realm" / str(i) / "SavedVariables"
                char.mkdir(parents=True)
                (char / "Offhand.lua").write_text('OffhandCharDB={characterGUID="%s"}\nOffhandLayoutDB={guid="%s"}'
                                                  % (guid, owner))
            forever.snapshot(root)
            script = Path(tmp) / "verify.lua"
            script.write_text("""
function GetBuildInfo() return nil,nil,nil,16001 end
for _, id in ipairs({"one","two","dup","","other"}) do
    OffhandCharDB, OffhandLayoutDB = nil, nil
    function UnitGUID() return id end
    dofile(arg[1])
    if id == "one" then assert(OffhandLayoutDB.guid == id) else assert(OffhandLayoutDB == nil) end
    assert(OffhandForeverCharacterRecovery.layouts.one.guid == "one")
    assert(not OffhandForeverCharacterRecovery.layouts.two and not OffhandForeverCharacterRecovery.layouts.dup)
end
function UnitGUID() return "one" end
OffhandLayoutDB = {guid="existing"}
dofile(arg[1])
assert(OffhandLayoutDB.guid == "existing")
""")
            subprocess.run(["lua", str(script), str(folder / "ForeverState.lua")], check=True)
