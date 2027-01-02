"""Exercise normal span/restore and the 20-second trial with a simulated desktop."""
from contextlib import ExitStack
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from offhand_companion import cli, core, trial, window
from offhand_companion.geometry import Display, Rect


class LayoutTrial(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        root = Path(stack.enter_context(TemporaryDirectory()))
        folder = root / "_forever_"
        addon = folder / "Interface/AddOns/Offhand"
        self.bridge = addon / "Core/CompanionTopology.lua"
        self.bridge.parent.mkdir(parents=True)
        (addon / "Offhand_Forever.toc").write_text(
            "## Version: 2.1.5\n## X-Offhand-Topology-Schemas: 1,2,3\n"
            "## X-Offhand-Companion-Protocol: 1\n## X-Offhand-Companion-Min-Version: 2.1.2-beta.19\n")
        self.bridge.write_bytes(b"-- player's original\r\n")
        self.state = str(root / "state")
        self.s = core.Settings(layout="dual", wow_folder=str(folder))
        self.monitors = [Display(1, "A", Rect(0, 0, 1200, 800), primary=True),
                         Display(2, "B", Rect(1200, 0, 1200, 800))]
        self.before = self.frame = Rect(22, 30, 800, 600)
        self.client = {"pid": 1, "window": 9, "start": "3", "boot": "abcd"}
        self.messages = []

        def mock(obj, name, **kw):
            return stack.enter_context(patch.object(obj, name, **kw))
        mock(core, "STATE_DIR", new=self.state)
        mock(core, "ORIGINAL_FILE", new=str(root / "original"))
        mock(core, "log")
        mock(core.displays, "current", side_effect=lambda **kw: self.monitors)
        mock(window, "find_wow", return_value=9)
        mock(window, "client_identity", side_effect=lambda wid: self.client)
        mock(core.session_state, "check_binding")
        mock(core, "_helper_prefix_or_none", return_value=None)
        mock(core, "_through_helper", side_effect=lambda s, wid, ds, target, result: result)
        mock(window, "geometry", side_effect=lambda wid: self.frame)
        mock(window, "session")
        mock(core.clipping, "owned", return_value=False)
        mock(window, "trial_style", return_value={"states": [], "hints": None, "monitors": None})
        self.place = mock(window, "place", side_effect=self.placement)
        self.undo = mock(window, "restore_trial_style", side_effect=self.restore_frame)

    def placement(self, wid, sess, monitors, target, method, **opts):
        before, self.frame = self.frame, target
        return window.PlaceResult(True, "fixture", target, "", before)

    def restore_frame(self, wid, style, bounds):
        self.frame = bounds
        return bounds

    @patch.object(core, "remote_session", return_value=False)
    def test_aim_needs_manual_confirmation_and_clips_only_visible_monitors(self, _):
        self.s.controller_aim = True
        self.assertFalse(core.span(self.s, self.messages.append, automatic=True))
        self.place.assert_not_called()
        with patch.object(core.clipping, "apply") as apply:
            self.assertTrue(core.span(self.s, self.messages.append), self.messages)
        apply.assert_called_once_with(9, [(1200, 0, 1200, 800), (2400, 0, 1200, 800)])
        self.assertIn("controllerAimActive = true", self.bridge.read_text())
        self.assertFalse(core.write_from_window(self.s, self.messages.append))  # no clip ownership

    def test_keep_defers_publication_and_manual_confirm_releases_hold(self):
        original = self.bridge.read_bytes()
        def keep(remaining, geometry):
            self.assertEqual(remaining, 20)
            self.assertIn("2400 x 800", geometry)
            self.assertEqual(self.bridge.read_bytes(), original)
            return True
        self.assertTrue(core.span(self.s, self.messages.append, trial_poll=keep), self.messages)
        self.assertIn(b"DUAL_DISPLAY", self.bridge.read_bytes())
        self.assertFalse(list(Path(self.state).glob("*.hold")))
        self.assertFalse(trial.pending_path(self.state, self.s.wow_folder).exists())
        self.undo.assert_not_called()

    def test_undo_holds_this_configuration_until_manual_span(self):
        original = self.bridge.read_bytes()
        self.assertFalse(core.span(self.s, self.messages.append, trial_poll=lambda *_: False))
        self.assertEqual(self.frame, self.before)
        self.assertEqual(self.bridge.read_bytes(), original)
        self.assertFalse(core.span(self.s, self.messages.append, automatic=True))
        self.assertEqual(self.place.call_count, 1)
        self.assertTrue(core.span(self.s, self.messages.append), self.messages)
        self.assertFalse(list(Path(self.state).glob("*.hold")))

    def test_external_change_is_preserved(self):
        def keep(*args):
            self.bridge.write_bytes(b"-- updater")
            return True
        self.assertFalse(core.span(self.s, self.messages.append, trial_poll=keep))
        self.assertEqual(self.frame, self.before)
        self.assertEqual(self.bridge.read_bytes(), b"-- updater")

    def test_addon_changed_while_publishing(self):
        update = core.topology.update_owned
        def concurrent(*args, **kwargs):
            self.bridge.write_bytes(b"-- external at publish")
            return update(*args, **kwargs)
        with patch.object(core.topology, "update_owned", side_effect=concurrent):
            self.assertFalse(core.span(self.s, self.messages.append, trial_poll=lambda *_: True))
        self.assertEqual(self.bridge.read_bytes(), b"-- external at publish")
        self.assertEqual(self.frame, self.before)
        self.assertFalse(core.session_state.load(self.state, self.s.wow_folder).get("active"))

    def test_display_change_between_prompt_and_keep_undoes(self):
        def unplug(*args):
            self.monitors.pop()
            return True
        original = self.bridge.read_bytes()
        self.assertFalse(core.span(self.s, self.messages.append, trial_poll=unplug))
        self.assertEqual(self.bridge.read_bytes(), original)
        self.assertEqual(self.frame, self.before)

    def test_pixel_comparison_uses_game_and_window_areas(self):
        p = core.preview(self.s, self.monitors)
        self.assertIn("2.00x Mainhand", core.window_pixels(p))
        self.assertIn("+300.0%", core.window_pixels(p, self.before))
        self.assertIn("+0.0%", core.window_pixels(p, p.frame))

    def test_offset_displays_report_unused_pixels(self):
        self.monitors[1] = Display(2, "B", Rect(1200, 200, 1200, 800))
        p = core.preview(self.s, self.monitors)
        self.assertIn("480,000 pixels (20.0%)", core.window_pixels(p))

    def test_mirrored_outputs_cannot_be_separate_roles(self):
        self.monitors[1] = Display(2, "B", self.monitors[0].frame)
        with self.assertRaisesRegex(core.PlanError, "overlap"):
            core.preview(self.s, self.monitors)
        self.place.assert_not_called()

    def test_window_moved_or_replaced_during_test(self):
        original = self.bridge.read_bytes()
        def moved(*args):
            self.frame = Rect(200, 40, 640, 480)
            return True
        self.assertFalse(core.span(self.s, self.messages.append, trial_poll=moved))
        self.undo.assert_not_called()
        self.assertEqual(self.bridge.read_bytes(), original)
        def replaced(*args):
            self.client = dict(self.client, pid=22)
            return True
        self.assertFalse(core.span(self.s, self.messages.append, trial_poll=replaced))
        self.undo.assert_not_called()

    def test_interrupted_trial_can_be_recovered_without_touching_layout(self):
        path, pending = trial.prepare(self.state, self.s.wow_folder, self.client, self.before,
                                      self.monitors[0].frame, {})
        self.frame = self.monitors[0].frame
        original = self.bridge.read_bytes()
        self.assertFalse(core.span(self.s, self.messages.append))
        self.assertTrue(core.restore(self.s, self.messages.append), self.messages)
        self.assertFalse(path.exists())
        self.assertEqual(self.frame, self.before)
        self.assertEqual(self.bridge.read_bytes(), original)

    def test_cli_cancels_at_review_before_moving_window(self):
        with patch.object(cli.sys, "stdin") as terminal, patch("builtins.print"):
            terminal.isatty.return_value = True
            terminal.readline.return_value = "\n"
            self.assertEqual(cli.cmd_test(self.s, None), 0)
        self.place.assert_not_called()
        self.assertEqual(self.frame, self.before)

    def test_expiry_uses_monotonic_time_and_cli_has_explicit_test(self):
        self.assertEqual(cli.parser().parse_args(["test"]).cmd, "test")
        now = [0.0]
        def advance(delay):
            now[0] += delay
        with self.assertRaisesRegex(ValueError, "expired"):
            trial.confirm(lambda *_: None, lambda: True, "", lambda: now[0], advance)
        self.assertEqual(now[0], 20)
