import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import test_prepare_beta51
from test_prepare_beta51 import archive, digest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
try:
    import prepare_beta56
    from prepare_beta56 import portable, release
    import reviewed_addon
finally:
    sys.path.pop(0)


class Beta56Tests(test_prepare_beta51.Beta51Tests):
    candidate = release

    def test_companion_marker(self):
        self.assertIn("<!-- offhand-companion-version: 2.1.9-beta.11 -->", self.draft["body"])


class PairedTests(unittest.TestCase):
    def setUp(self):
        self.files = {"Offhand.exe": b"tested", "LICENSE": b"", "README.txt": b""}
        self.zip = archive(self.files)
        self.body = (ROOT / portable.document).read_text(encoding="utf-8")
        for mock in (
            patch.object(prepare_beta56, "git", return_value=self.body.encode()),
            patch.dict(portable.hashes, {portable.archive: digest(self.zip)}),
            patch.object(release, "executable", digest(self.files["Offhand.exe"])),
        ):
            mock.start()
            self.addCleanup(mock.stop)

    def test_portable_draft(self):
        with TemporaryDirectory() as base:
            (Path(base) / portable.archive).write_bytes(self.zip)
            assets, body = portable.prepare(Path(base))
        self.assertEqual(set(assets), {portable.archive, reviewed_addon.CHECKSUMS})
        self.assertIn(release.executable.encode(), assets[reviewed_addon.CHECKSUMS])
        draft = dict(draft=True, prerelease=True, tag_name=portable.tag, body=body,
                     assets=[dict(name=name, id=i) for i, name in enumerate(assets)])
        portable.verify_draft(draft, list(assets.values()).__getitem__)
        for name in assets:
            with self.subTest(name=name), self.assertRaises(ValueError):
                changed = {**assets, name: b"wrong"}
                portable.verify_draft(draft, list(changed.values()).__getitem__)
        draft["assets"].append(dict(name="Offhand.exe", id=2))
        with self.assertRaisesRegex(ValueError, "Unexpected draft"):
            portable.verify_draft(draft, self.fail)

    def test_bad_portable_stops_before_staging_addon(self):
        with TemporaryDirectory() as base, patch.object(portable, "check_source"):
            output = Path(base) / "staged"
            (Path(base) / portable.archive).write_bytes(b"unexpected")
            with patch.object(sys, "argv", ["review", "stage", base, str(output)]), \
                    patch.object(sys, "stdout"), self.assertRaisesRegex(ValueError, "portable archive"):
                release.main(paired=portable)
            self.assertFalse(output.exists())

    def test_payload_still_checked_if_outer_hash_updated(self):
        for name, reason in (("Offhand.exe", "embedded Companion"), ("extra.txt", "portable contents")):
            data = archive({**self.files, name: b"changed"})
            with self.subTest(name=name), patch.dict(portable.hashes, {portable.archive: digest(data)}):
                with self.assertRaisesRegex(ValueError, reason):
                    portable.verify_payload({portable.archive: data})

    def test_wrong_marker(self):
        with patch.object(prepare_beta56, "git", return_value=b"<!-- offhand-companion-version: 2.1.9-beta.9 -->"):
            with self.assertRaisesRegex(ValueError, "version marker"):
                portable.notes()

    def test_source_and_tag_guards(self):
        with patch.object(release, "check_source"), patch.object(reviewed_addon, "git", return_value=b""):
            with self.assertRaisesRegex(ValueError, "Missing reviewed tag"):
                portable.check_source(require_tag=True)
            with self.assertRaisesRegex(ValueError, "notes changed"):
                portable.check_source()
        workflow = (ROOT / ".github/workflows/release.yml").read_text()
        self.assertIn(f"github.ref_name != '{release.tag}'", workflow)
        self.assertIn("'!v2.1.9-beta.*'", workflow)


class ReceiptTests(unittest.TestCase):
    def test_proof_and_receipts(self):
        report = json.loads(release.metadata()[release.report])
        self.assertEqual(report["files"], 305)
        self.assertEqual(report["revision"], portable.source)
        receipt = dict(package_sha256=release.hashes[release.addon], companion_sha256=release.executable)

        def git(command, *args):
            return json.dumps(receipt).encode() if command == "show" else b""

        with patch.object(reviewed_addon, "git", git), patch.dict(
            reviewed_addon.VERIFIER, addon_files=lambda *_: {}
        ):
            release.check_source()
            for field in receipt:
                with self.subTest(field=field), patch.dict(receipt, {field: "wrong"}):
                    with self.assertRaisesRegex(ValueError, "live evidence"):
                        release.check_source()
