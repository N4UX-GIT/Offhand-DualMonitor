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
        data = (ROOT / 'Media/SetupTour.blp').read_bytes()
        # Raw BGRA produced coloured noise on Forever 1.60.1.71619.
        self.assertEqual(struct.unpack_from('<4sI4B2I', data),
                         (b'BLP2', 1, 2, 8, 7, 1, 512, 256))
        offsets = struct.unpack_from('<16I', data, 20)
        sizes = struct.unpack_from('<16I', data, 84)
        cursor = 1172
        for level in range(10):
            width, height = max(1, 512 >> level), max(1, 256 >> level)
            size = ((width+3)//4) * ((height+3)//4) * 16
            self.assertEqual((offsets[level], sizes[level]), (cursor, size))
            cursor += size
        self.assertEqual(len(data), cursor)
        self.assertFalse(any(offsets[10:] + sizes[10:]))
