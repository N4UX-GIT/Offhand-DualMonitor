import hashlib
import io
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
try:
    import prepare_beta51
    import reviewed_addon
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
    candidate = prepare_beta51.release

    def setUp(self):
        addon = {"Offhand/a.lua": b"return true"}
        self.bundle = {
            **addon, reviewed_addon.EXE: b"published",
            "Companion/LICENSE": b"", "Companion/Linux.md": b"",
            "Companion/README.txt": b"", "README.md": b"",
            "RELEASE_NOTES.md": b"notes\r\n", "SECURITY.md": b"",
        }
        candidate = self.candidate
        payload = {candidate.addon: archive(addon), candidate.complete: archive(self.bundle)}
        for mock in (
            patch.object(reviewed_addon, "git", return_value=b"notes\n"),
            patch.dict(self.candidate.hashes, {name: digest(value) for name, value in payload.items()}),
            patch.object(self.candidate, "executable", digest(b"published")),
        ):
            mock.start()
            self.addCleanup(mock.stop)
        self.data = {**payload, **self.candidate.metadata()}
        self.draft = dict(draft=True, prerelease=True, tag_name=candidate.tag,
                          body=candidate.notes().replace("\n", "\r\n"),
                          assets=[dict(name=name, id=i) for i, name in enumerate(self.data)])

    def test_reviewed_draft(self):
        self.candidate.verify_draft(self.draft, list(self.data.values()).__getitem__)

    def test_wrong_draft_rejected_before_download(self):
        assets = self.draft["assets"]
        for key, value in (("draft", False), ("prerelease", False), ("body", "older notes"),
                           ("tag_name", "v2.1.5-beta.50"), ("assets", assets[:-1]),
                           ("assets", assets + [dict(name=reviewed_addon.EXE, id=4)]),
                           ("assets", assets + assets[:1])):
            with self.subTest(key=key, value=value), self.assertRaisesRegex(ValueError, "Unexpected draft"):
                self.candidate.verify_draft({**self.draft, key: value}, self.fail)

    def test_each_asset_is_checked(self):
        for name in self.data:
            changed = {**self.data, name: self.data[name] + b"changed"}
            with self.subTest(name=name), self.assertRaises(ValueError):
                self.candidate.verify_draft(self.draft, list(changed.values()).__getitem__)

    def test_bundle_contents_checked_independently_of_outer_hash(self):
        for name, error in ((reviewed_addon.EXE, "published Companion"), ("Offhand/a.lua", "Different addon"),
                            ("Offhand/unexpected.lua", "Unexpected bundle"), ("RELEASE_NOTES.md", "bundle notes")):
            replacement = archive({**self.bundle, name: b"changed"})
            changed = {self.candidate.complete: digest(replacement)}
            with self.subTest(name=name), patch.dict(self.candidate.hashes, changed):
                with self.assertRaisesRegex(ValueError, error):
                    self.candidate.verify_payload({**self.data, self.candidate.complete: replacement})

    def test_missing_or_mismatched_tag(self):
        with patch.object(reviewed_addon, "git", return_value=b""), self.assertRaisesRegex(ValueError, "Missing"):
            self.candidate.check_source(require_tag=True)
        with self.assertRaisesRegex(ValueError, "Wrong tag"):
            self.candidate.check_source()
