import hashlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import published_assets


class PublishedAssetsTest(unittest.TestCase):
    def test_cache_requires_receipt_digest_even_after_first_download(self):
        sources = {
            "2.1.5-beta.29": "https://edge.forgecdn.net/files/9545/550",
            "2.1.5-beta.30": f"{published_assets.RELEASES}/v2.1.5-beta.30",
        }
        for version, source in sources.items():
            with self.subTest(version=version):
                self.check_cache(version, source)

    def check_cache(self, version, source):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            prepared = root / "Release" / "Prepared" / version
            prepared.mkdir(parents=True)
            receipt = {"version": version, "archiveSha256": hashlib.sha256(b"reviewed").hexdigest()}
            (prepared / "addon.json").write_text(json.dumps(receipt), encoding="utf-8")
            with patch.object(published_assets, "urlopen", return_value=io.BytesIO(b"reviewed")) as fetch:
                cache = published_assets.restore(version, root)
                published_assets.restore(version, root)
                fetch.assert_called_once_with(
                    f"{source}/Offhand-v{version}.zip", timeout=60)
            archive = cache / f"Offhand-v{version}.zip"
            self.assertEqual(archive.read_bytes(), b"reviewed")
            archive.write_bytes(b"corrupt cache")
            with patch.object(published_assets, "urlopen", return_value=io.BytesIO(b"bad download")):
                with self.assertRaisesRegex(ValueError, "SHA-256"):
                    published_assets.restore(version, root)
            self.assertEqual(archive.read_bytes(), b"corrupt cache")
            self.assertFalse((prepared / archive.name).exists())
