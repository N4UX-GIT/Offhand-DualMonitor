import importlib.util
import io
from pathlib import Path
import unittest
from unittest.mock import patch

path = Path(__file__).resolve().parents[1] / "scripts/check-dpp-release.py"
spec = importlib.util.spec_from_file_location("dpp_release", path)
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class DPPReleaseTests(unittest.TestCase):
    def test_project_and_version(self):
        tag = '<div data-latest="v0.8.2" data-project="1823748">'
        self.assertEqual(release.published(tag), "0.8.2")
        for invalid in ("", tag.replace("1823748", "12"), tag.replace("2\"", "2-beta\""),
                        tag + tag.replace("0.8.2", "0.9.0")):
            with self.assertRaises(ValueError):
                release.published(invalid)

    def test_changed_release_requires_review(self):
        self.assertEqual(release.reviewed(), "0.8.5")
        response = io.BytesIO(b'<div data-project="1823748" data-latest="v0.8.3">')
        with patch.object(release, "urlopen", return_value=response):
            with self.assertRaisesRegex(ValueError, "0.8.3 differs"):
                release.check()
