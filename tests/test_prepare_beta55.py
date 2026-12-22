import json
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

import test_prepare_beta51

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
try:
    import prepare_beta55
    import reviewed_addon
finally:
    sys.path.pop(0)


class Beta55Tests(test_prepare_beta51.Beta51Tests):
    candidate = prepare_beta55.release

    def test_companion_version_in_draft(self):
        self.assertIn("<!-- offhand-companion-version: 2.1.9-beta.9 -->", self.draft["body"])


class ReleaseChecks(unittest.TestCase):
    def test_tag_skips_legacy_packaging(self):
        workflow = (ROOT / ".github/workflows/release.yml").read_text()
        self.assertIn(f"github.ref_name != '{prepare_beta55.release.tag}'", workflow)

    def test_report_tracks_reviewed_files(self):
        release = prepare_beta55.release
        report = json.loads(release.metadata()[release.report])
        self.assertEqual(report["files"], 297)
        self.assertEqual(report["sha256"], release.hashes[release.addon])
        self.assertEqual(report["revision"], release.source)

    def test_live_evidence_must_match_both_archives(self):
        release = prepare_beta55.release
        receipt = dict(package_sha256=release.hashes[release.addon], companion_sha256=release.executable)

        def git(command, *args):
            return json.dumps(receipt).encode() if command == "show" else b""

        with patch.object(reviewed_addon, "git", git), patch.dict(
            reviewed_addon.VERIFIER, addon_files=lambda *_: {}
        ):
            release.check_source()
            for field in receipt:
                with self.subTest(field=field), patch.dict(receipt, {field: "different"}):
                    with self.assertRaisesRegex(ValueError, "live evidence"):
                        release.check_source()
