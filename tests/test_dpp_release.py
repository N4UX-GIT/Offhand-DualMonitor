import importlib.util
import io
import json
from pathlib import Path
import unittest
from unittest.mock import patch
import zipfile

path = Path(__file__).resolve().parents[1] / "scripts/check-dpp-release.py"
spec = importlib.util.spec_from_file_location("dpp_release", path)
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


def file(version, file_id, **changes):
    return {
        "fileName": f"DefaultUIPlusPlus-v{version}.zip",
        "id": file_id,
        "dateCreated": "2026-12-25T00:00:00Z",
        "gameVersionTypeIds": [release.FOREVER],
        "projectId": release.PROJECT,
        "releaseType": 1,
        **changes,
    }


def compressed(files):
    data = io.BytesIO()
    with zipfile.ZipFile(data, "w") as package:
        for name, body in files.items():
            package.writestr(name, body)
    return data.getvalue()


class DPPReleaseTests(unittest.TestCase):
    def test_selects_stable_forever_file(self):
        rows = [file("0.8.7", 10), file("0.8.8", 11), file("0.8.9", 12, releaseType=2),
                file("0.9.0", 13, gameVersionTypeIds=[1]), file("0.9.1", 14, projectId=1),
                file("0.9.2", 15, isEarlyAccessContent=True)]
        self.assertEqual(release.published({"data": rows}), ("0.8.8", 11))
        with self.assertRaises(ValueError):
            release.published({"data": rows[2:]})
        with self.assertRaisesRegex(ValueError, "ZIP name"):
            release.published({"data": [*rows, file("0.9.3", 16, fileName="renamed.zip")]})

    def test_changed_release_or_same_version_repack_requires_review(self):
        expected = release.reviewed()
        for version in ("9.0.0", expected):
            with self.subTest(version=version):
                payload = json.dumps({"data": [file(version, 1)]}).encode()
                with patch.object(release, "fetch", return_value=payload) as fetch:
                    with self.assertRaisesRegex(ValueError, "differs from reviewed"):
                        release.check()
                    fetch.assert_called_once()

    def test_check_rejects_replaced_archive_bytes(self):
        expected = release.reviewed()
        file_id, _ = release.REVIEWED[expected]
        payload = json.dumps({"data": [file(expected, file_id)]}).encode()
        with patch.object(release, "fetch", side_effect=[payload, b"changed"]):
            with self.assertRaisesRegex(ValueError, "ZIP differs"):
                release.check()

    def test_metadata_warning_mode_does_not_download_zip(self):
        expected = release.reviewed()
        file_id, _ = release.REVIEWED[expected]
        payload = json.dumps({"data": [file(expected, file_id)]}).encode()
        with patch.object(release, "fetch", return_value=payload) as fetch:
            self.assertIsNone(release.check(verify_archive=False))
            fetch.assert_called_once()

    def test_compares_runtime_without_loading_vendor_code(self):
        core = "DefaultUIPlusPlus/DefaultUIPlusPlus.toc"
        action = "DefaultUIPlusPlus_ActionBars/Module.lua"
        base = compressed({core: "version", action: "error('never run this')", "ReadMe.txt": "old"})
        updated = compressed({core: "version", action: "new Lua", "ReadMe.txt": "new"})
        with patch("builtins.print") as output:
            self.assertTrue(release.show_changes(release.zip_runtime(io.BytesIO(base)),
                                                 release.zip_runtime(io.BytesIO(updated))))
            output.assert_called_once_with("Changed: defaultuiplusplus_actionbars/module.lua")


if __name__ == "__main__":
    unittest.main()
