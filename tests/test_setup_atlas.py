"""Keep the web/Companion and Forever tour atlases on the same tile grid."""
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class SetupAtlas(unittest.TestCase):
    def test_forever_texture(self):
        png = (ROOT / 'Website/assets/setup-tour.png').read_bytes()
        self.assertEqual(png[:8], b'\x89PNG\r\n\x1a\n')
        self.assertEqual(struct.unpack_from('>2I', png, 16), (512, 256))
        self.check_texture('SetupTour.blp', 512, 256)

    def test_no_replay_control(self):
        self.assertFalse((ROOT / 'Media/SetupReplay.blp').exists())
        for file in ('UI/SetupVisuals.lua', 'UI/WorkspaceVisuals.lua', 'scripts/build-setup-art.ps1'):
            self.assertNotIn('SetupReplay.blp', (ROOT / file).read_text(encoding='utf-8'))

    def check_texture(self, name, w, h):
        data = (ROOT / 'Media' / name).read_bytes()
        # Raw BGRA produced coloured noise on Forever 1.60.1.71619.
        self.assertEqual(struct.unpack_from('<4sI4B2I', data),
                         (b'BLP2', 1, 2, 8, 7, 1, w, h))
        offsets = struct.unpack_from('<16I', data, 20)
        sizes = struct.unpack_from('<16I', data, 84)
        cursor = 1172
        count = max(w, h).bit_length()
        for level in range(count):
            width, height = max(1, w >> level), max(1, h >> level)
            size = ((width+3)//4) * ((height+3)//4) * 16
            self.assertEqual((offsets[level], sizes[level]), (cursor, size))
            cursor += size
        self.assertEqual(len(data), cursor)
        self.assertFalse(any(offsets[count:] + sizes[count:]))
