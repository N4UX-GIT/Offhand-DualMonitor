import hashlib
import io
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
try:
    import prepare_beta51 as release
finally:
    sys.path.pop(0)


def archive(files):
    buffer = io.BytesIO()
    with zipfile.ZipFile(buffer, "w") as output:
        for name, data in files.items():
            output.writestr(name, data)
    return buffer.getvalue()


def digest(data):
    return hashlib.sha256(data).hexdigest()


class Beta51Tests(unittest.TestCase):
    def setUp(self):
        addon = {"Offhand/a.lua": b"return true"}
        self.bundle = {
            **addon, release.EXE: b"published",
            "Companion/LICENSE": b"", "Companion/Linux.md": b"",
            "Companion/README.txt": b"", "README.md": b"",
            "RELEASE_NOTES.md": b"notes\r\n", "SECURITY.md": b"",
        }
        payload = {release.ADDON: archive(addon), release.COMPLETE: archive(self.bundle)}
        for mock in (
            patch.object(release, "git", return_value=b"notes\n"),
            patch.dict(release.HASHES, {name: digest(value) for name, value in payload.items()}),
            patch.dict(release.BETA50_HASHES, {release.EXE: digest(b"published")}),
        ):
            mock.start()
            self.addCleanup(mock.stop)
        self.data = {**payload, **release.metadata()}
        self.draft = dict(draft=True, prerelease=True, tag_name=release.TAG,
                          body=release.notes().replace("\n", "\r\n"),
                          assets=[dict(name=name, id=i) for i, name in enumerate(self.data)])

    def test_reviewed_draft(self):
        release.verify_draft(self.draft, list(self.data.values()).__getitem__)

    def test_wrong_draft_rejected_before_download(self):
        assets = self.draft["assets"]
        for key, value in (("draft", False), ("prerelease", False), ("body", "older notes"),
                           ("tag_name", "v2.1.5-beta.50"), ("assets", assets[:-1]),
                           ("assets", assets + [dict(name=release.EXE, id=4)]),
                           ("assets", assets + assets[:1])):
            with self.subTest(key=key, value=value), self.assertRaisesRegex(ValueError, "Unexpected draft"):
                release.verify_draft({**self.draft, key: value}, self.fail)

    def test_each_asset_is_checked(self):
        for name in self.data:
            changed = {**self.data, name: self.data[name] + b"changed"}
            with self.subTest(name=name), self.assertRaises(ValueError):
                release.verify_draft(self.draft, list(changed.values()).__getitem__)

    def test_bundle_contents_checked_independently_of_outer_hash(self):
        for name, error in ((release.EXE, "published Companion"), ("Offhand/a.lua", "Different addon"),
                            ("Offhand/unexpected.lua", "Unexpected bundle"), ("RELEASE_NOTES.md", "bundle notes")):
            replacement = archive({**self.bundle, name: b"changed"})
            with self.subTest(name=name), patch.dict(release.HASHES, {release.COMPLETE: digest(replacement)}):
                with self.assertRaisesRegex(ValueError, error):
                    release.verify_payload({**self.data, release.COMPLETE: replacement})

    def test_missing_or_mismatched_tag(self):
        with patch.object(release, "git", return_value=b""), self.assertRaisesRegex(ValueError, "Missing"):
            release.check_source(require_tag=True)
        with self.assertRaisesRegex(ValueError, "Wrong tag"):
            release.check_source()
