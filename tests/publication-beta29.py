"""Exercise the production Beta 29 publisher's drift and release safeguards."""
from pathlib import Path
import importlib.util
import io
import json
import shutil
import subprocess
import sys
import unittest
import urllib.error
import uuid
import zipfile
from unittest.mock import patch

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'scripts'))
from published_assets import restore


def module(name, file):
    spec = importlib.util.spec_from_file_location(name, ROOT / 'scripts' / file)
    result = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(result)
    return result


publication = module('beta29_publication', 'Prepare-Beta29Publication.py')
guard = module('beta29_guard', 'Assert-Beta29Draft.py')


class Publication(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        native = restore('2.1.5')
        # Keep fixtures under ignored dist for inspection, without recursive deletion.
        cls.fixture = ROOT / 'dist' / ('publication-beta29-test-' + uuid.uuid4().hex)
        cls.fixture.mkdir(parents=True)
        receipt = ROOT / 'Release/Prepared/2.1.5-beta.29/addon.json'
        files = json.loads(receipt.read_text(encoding='utf-8-sig'))['files']
        dest = cls.fixture / receipt.relative_to(ROOT)
        dest.parent.mkdir(parents=True)
        shutil.copy2(receipt, dest)
        cache = restore(publication.VERSION, cls.fixture)
        cls.addon = cache / f'Offhand-v{publication.VERSION}.zip'
        for rel in publication.native_inputs(ROOT):
            dest = cls.fixture / rel
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(subprocess.check_output(
                ['git', 'show', f'{publication.NATIVE_REVISION}:{rel}'], cwd=ROOT))
        # Historical Beta 29 tests use its immutable product bytes.
        with zipfile.ZipFile(cls.addon) as z:
            for name in files:
                dest = cls.fixture / name[len('Offhand/'):]
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(z.read(name))
        cls.native = cls.fixture / 'Companion/Prepared/2.1.5'
        shutil.copytree(native, cls.native)

    def test_valid_exact_subject(self):
        publication.validate(self.fixture, self.native)

    def test_drift_rejected(self):
        for rel in ('Core/Viewport.lua',
                    'Companion/Prepared/2.1.5/Offhand.exe',
                    'Companion/Prepared/2.1.5/' + publication.PORTABLE,
                    'Companion/Prepared/2.1.5/release.json', 'Companion/Source/Program.cs'):
            with self.subTest(path=rel):
                p = self.fixture / rel
                original = p.read_bytes()
                try:
                    p.write_bytes(original + b'changed')
                    with self.assertRaises((ValueError, json.JSONDecodeError)):
                        publication.validate(self.fixture, self.native)
                finally:
                    p.write_bytes(original)

    def test_corrupt_archive_and_download_rejected(self):
        original = self.addon.read_bytes()
        try:
            self.addon.write_bytes(b'corrupt cache')
            with patch('published_assets.urlopen', return_value=io.BytesIO(b'corrupt download')):
                with self.assertRaisesRegex(ValueError, 'SHA-256'):
                    publication.validate(self.fixture, self.native)
        finally:
            self.addon.write_bytes(original)

    def test_added_runtime_file_rejected(self):
        p = self.fixture / 'Core/Unexpected.lua'
        p.write_text('-- unreviewed source\n', encoding='utf-8')
        try:
            with self.assertRaisesRegex(ValueError, 'inventory drift'):
                publication.validate(self.fixture, self.native)
        finally:
            # Preserve the fixture evidence outside the product tree.
            p.rename(self.fixture / 'Unexpected.lua.fixture')

    def test_bundle_entry_boundary(self):
        output = self.fixture / 'boundary-test.zip'
        with self.assertRaisesRegex(ValueError, 'Private/development'):
            publication.verified_zip({'Offhand/WTF/SavedVariables.lua': b'private'}, output)
        publication.verified_zip({'Offhand/Core/Example.lua': b'-- known bytes'}, output)

    def test_workflow_lanes(self):
        text = (ROOT / '.github/workflows/release.yml').read_text(encoding='utf-8-sig')
        old = text.split('\n  prepare-215:\n')[1].split('\n  prepare-215-beta29:\n')[0]
        self.assertIn('Stage Pre-Release Beta 28', old)
        self.assertIn('Stage Companion 2.1.5 separately', old)
        lane = text.split('\n  prepare-215-beta29:\n')[1]
        self.assertIn("github.ref_name == 'v2.1.5-beta.29'", lane)
        self.assertIn('draft: true', lane)
        self.assertIn('prerelease: true', lane)
        self.assertIn('make_latest: false', lane)
        self.assertIn('Assert-Beta29Draft.py', lane)
        self.assertNotIn('Restore-FrozenCompanion.ps1', lane)
        self.assertIn("github.ref_name != 'v2.1.5-beta.29'", text.split('\n  prepare-213:')[0])


class DraftGuard(unittest.TestCase):
    def test_draft_allowed(self):
        body = io.BytesIO(json.dumps({'tag_name': 'v2.1.5-beta.29', 'draft': True}).encode())
        with patch.object(guard.urllib.request, 'urlopen', return_value=body):
            guard.check('N4UX-GIT/Offhand-DualMonitor', 'fixture-token')

    def test_published_rejected(self):
        body = io.BytesIO(json.dumps({'tag_name': 'v2.1.5-beta.29', 'draft': False}).encode())
        with patch.object(guard.urllib.request, 'urlopen', return_value=body):
            with self.assertRaisesRegex(ValueError, 'Published'):
                guard.check('N4UX-GIT/Offhand-DualMonitor', 'fixture-token')

    def test_missing_allowed_auth_error_rejected(self):
        for status in (404, 401):
            error = urllib.error.HTTPError('https://api.github.com/', status, 'fixture', {}, None)
            with patch.object(guard.urllib.request, 'urlopen', side_effect=error):
                if status == 404:
                    guard.check('N4UX-GIT/Offhand-DualMonitor', 'fixture-token')
                else:
                    with self.assertRaisesRegex(RuntimeError, 'HTTP 401'):
                        guard.check('N4UX-GIT/Offhand-DualMonitor', 'fixture-token')


if __name__ == '__main__':
    unittest.main(verbosity=2)
