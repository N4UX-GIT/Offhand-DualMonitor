"""Keep publisher checks independent from verified archive replays."""
from contextlib import nullcontext
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("zones", Path(__file__).resolve().parents[1] / "scripts/check-zone-providers.py")
zones = importlib.util.module_from_spec(spec)
spec.loader.exec_module(zones)


class ZoneChecks(unittest.TestCase):
    def test_drift_and_broken_archive_do_not_skip_other_pins(self):
        def get(name, project, version, file_id, digest):
            if version == 879:
                raise zones.BadZipFile("broken")
            return nullcontext(version)

        with patch.object(zones, "current_forever_file", return_value={"id": 0, "fileName": "new.zip"}) as latest, \
                patch.object(zones, "check", side_effect=get), patch.object(zones, "replay") as replay, \
                patch.object(zones.subprocess, "run") as run:
            failures = zones.review(None, True)
        self.assertEqual(len(failures), 4)
        self.assertEqual(latest.call_count, 3)
        self.assertIn("Baganator 879: broken", failures)
        self.assertEqual([call.args[0] for call in replay.call_args_list], [250, 251])
        self.assertEqual(run.call_count, 3)

    def test_compare_installed_only_to_its_reviewed_version(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(zones, "check_latest"), \
                patch.object(zones, "check", side_effect=lambda *pin: nullcontext(pin[2])), \
                patch.object(zones, "compare_installed") as compare:
            addons = Path(tmp)
            for name, version in (("Baganator", 878), ("Chattynator", 252), ("Syndicator", 296)):
                (addons / name).mkdir()
                (addons / name / f"{name}.toc").write_text(f"## Version: {version}\n")
            failures = zones.review(addons, False)
            self.assertEqual(len(failures), 1)
            self.assertIn("Chattynator installed", failures[0])
            self.assertEqual([call.args[0] for call in compare.call_args_list], [878, 296])
