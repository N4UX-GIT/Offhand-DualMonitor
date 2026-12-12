"""Offline release checks. No GitHub operations or repository tags are needed."""

import hashlib
import io
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import prepare_beta50 as release
sys.path.pop(0)


def archive(files):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w") as z:
        for name, data in files.items():
            z.writestr(name, data)
    return stream.getvalue()


class Beta50Review(unittest.TestCase):
    def setUp(self):
        self.tag = release.COMPANION
        self.exe = b"test companion"
        self.payload = {
            release.EXE: self.exe,
            release.PORTABLE: archive({release.EXE: self.exe, "README.txt": b"", "LICENSE": b""}),
        }
        hashes = {k: hashlib.sha256(v).hexdigest() for k, v in self.payload.items()}
        mock = patch.dict(release.HASHES, hashes)
        mock.start()
        self.addCleanup(mock.stop)
        self.payload.update(release.metadata(self.tag))
        self.contents = list(self.payload.values())
        self.draft = {
            "tag_name": self.tag, "draft": True, "prerelease": True, "body": release.notes(self.tag),
            "assets": [{"id": i, "name": k} for i, k in enumerate(self.payload)],
        }

    def test_companion_draft_and_release_boundaries(self):
        release.verify_draft(self.tag, self.draft, self.contents.__getitem__)
        self.assertFalse(set(release.FILES[release.ADDON]) & set(self.payload))
        self.assertIn(release.REPORT, release.metadata(release.ADDON))
        for tag in release.FILES:
            self.assertIn("<!-- offhand-companion-version: 2.1.9-beta.7 -->", release.notes(tag))

    def test_published_wrong_tag_notes_or_assets_never_download(self):
        for change in (dict(draft=False), dict(prerelease=False), dict(tag_name=release.ADDON), dict(body=None),
                       dict(assets=[]), dict(assets=self.draft["assets"] * 2),
                       dict(assets=self.draft["assets"] + [{"name": "store.msix"}])):
            with self.subTest(change=change), self.assertRaises(ValueError):
                release.verify_draft(self.tag, {**self.draft, **change}, self.fail)

    def test_reject_altered_release_bytes(self):
        for i in range(len(self.contents)):
            def download(asset):
                return self.contents[asset] + (b"modified" if i == asset else b"")
            with self.subTest(asset=i), self.assertRaises(ValueError):
                release.verify_draft(self.tag, self.draft, download)

    def test_reject_unmatched_binary_inside_reviewed_container(self):
        self.payload[release.PORTABLE] = archive({release.EXE: b"other", "README.txt": b"", "LICENSE": b""})
        release.HASHES[release.PORTABLE] = hashlib.sha256(self.payload[release.PORTABLE]).hexdigest()
        with self.assertRaisesRegex(ValueError, "embedded"):
            release.verify_payload(self.tag, self.payload)

    def test_bundle_must_contain_identical_addon(self):
        data = {release.ADDON_ZIP: archive({"Offhand/a": b"A"}),
                release.BUNDLE: archive({"Offhand/a": b"B", release.EXE: self.exe})}
        for name, body in data.items():
            release.HASHES[name] = hashlib.sha256(body).hexdigest()
        with self.assertRaisesRegex(ValueError, "Bundle content"):
            release.verify_payload(release.ADDON, data)

    def test_missing_tag_and_wrong_revision(self):
        with patch.object(release, "git", return_value=b""), self.assertRaisesRegex(ValueError, "Missing"):
            release.check_source(self.tag, require_tag=True)
        with patch.object(release, "git", side_effect=[b"tag", b"another commit"]), self.assertRaisesRegex(ValueError, "different revision"):
            release.check_source(self.tag)

    def test_bad_input_never_stages(self):
        with tempfile.TemporaryDirectory() as tmp:
            src = Path(tmp)
            for name in release.HASHES:
                (src / name).write_bytes(b"wrong")
            with self.assertRaises(ValueError):
                release.stage(src, src / "out")
            self.assertFalse((src / "out").exists())
