from pathlib import Path
import tempfile
import unittest

from offhand_companion import coverage
from offhand_companion.geometry import Rect, Display


class CoverageTests(unittest.TestCase):
    def test_display_coordinates_relative_to_drawable(self):
        monitors = [Display(1, "main", Rect(100, -20, 800, 600))]
        fields = coverage.fields(Rect(150, 10, 400, 300), monitors)
        self.assertEqual(fields, "width=400,height=300,displays={{x=-50,y=-270,width=800,height=600}}")
        self.assertIsNone(coverage.fields(Rect(0, 0, 0, 1), monitors))

    def test_heartbeat_switch_and_foreign_edits(self):
        with tempfile.TemporaryDirectory() as location:
            first, second = (Path(location) / n for n in ("one", "two"))
            first.write_bytes(coverage.EMPTY.replace(b"\n", b"\r\n"))
            publisher = coverage.Publisher()
            publisher.update(first, "width=1", 100)
            original = first.read_bytes()
            publisher.update(first, "width=1", 114)
            self.assertEqual(first.read_bytes(), original)
            publisher.update(first, "width=1", 115)
            self.assertIn(b"observedAt=115,", first.read_bytes())
            publisher.update(second, "width=2", 116)
            self.assertEqual(first.read_bytes(), coverage.EMPTY)
            self.assertFalse(second.exists())
            second.write_bytes(coverage.EMPTY)
            publisher.update(second, "width=2", 117)
            second.write_bytes(b"-- User's replacement")
            publisher.withdraw()
            publisher.update(second, "width=2", 150)
            self.assertEqual(second.read_bytes(), b"-- User's replacement")

    def test_separate_trial_process_withdraws_only_linux_record(self):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "Interface/AddOns/Offhand/Core" / coverage.FILENAME
            path.parent.mkdir(parents=True)
            path.write_bytes(coverage.EMPTY)
            publisher = coverage.Publisher()
            publisher.update(path, "width=1", 100)
            coverage.suspend_trial(folder)
            self.assertEqual(path.read_bytes(), coverage.EMPTY)
            foreign = coverage.MARKER + b"\n-- Another provider\n"
            path.write_bytes(foreign)
            coverage.suspend_trial(folder)
            self.assertEqual(path.read_bytes(), foreign)
