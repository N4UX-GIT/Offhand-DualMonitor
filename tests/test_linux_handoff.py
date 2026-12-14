import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LINUX_VERSION = "0.9.0"
spec = importlib.util.spec_from_file_location("handoff", ROOT / "scripts/stage-linux-companion.py")
handoff = importlib.util.module_from_spec(spec)
spec.loader.exec_module(handoff)


class LinuxHandoff(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.src = self.root / "incoming"
        self.src.mkdir()
        self.pin = self.root / "Release/Linux/v1.2.3/SHA256SUMS.txt"
        self.pin.parent.mkdir(parents=True)
        rows = []
        for name in sorted(handoff.PACKAGES):
            data = name.encode()
            (self.src / name).write_bytes(data)
            rows.append(f"{hashlib.sha256(data).hexdigest()}  {name}\n")
        self.pin.write_text("".join(rows))
        self.sums = self.src / handoff.SUMS
        self.sums.write_bytes(self.pin.read_bytes())

    def test_reviewed_manifests(self):
        pins = list((ROOT / "Release/Linux").glob("v*/SHA256SUMS.txt"))
        self.assertTrue(pins)
        for pin in pins:
            self.assertEqual(set(handoff.manifest(pin)), handoff.PACKAGES)

    def test_repository_build_matches_reviewed_release(self):
        build = ROOT / "Companion/Linux/Build"
        pin = Path("Release/Linux") / f"v{LINUX_VERSION}" / handoff.SUMS
        self.assertEqual((build / handoff.SUMS).read_bytes(), (ROOT / pin).read_bytes())
        # Exercise the same offline bundle checks as a new candidate, without touching dist/.
        (self.root / pin).parent.mkdir(parents=True, exist_ok=True)
        (self.root / pin).write_bytes((ROOT / pin).read_bytes())
        handoff.stage(LINUX_VERSION, build, self.root)

    def test_public_download_links(self):
        page = f"https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/linux-companion-v{LINUX_VERSION}"
        install = "https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install"
        for name in ("Website/index.html", "Website/support.html", "Website/companion.html",
                     "docs/CURSEFORGE_DESCRIPTION.md", "Companion/Linux.md", "README.md",
                     "Core/Init.lua", "UI/Options.lua", "UI/WhatsNew.lua"):
            content = (ROOT / name).read_text(encoding="utf-8")
            self.assertIn(install, content, name)
            self.assertNotIn("/releases/tag/linux-companion-", content, name)
            self.assertNotIn("/blob/main/Companion/Linux.md", content, name)
            self.assertNotIn("offhand-linux-companion-releases", content, name)
        readme = (ROOT / "Companion/Linux/README.md").read_text(encoding="utf-8")
        section = readme.split("\n## Install\n", 1)[1].split("\n## ", 1)[0]
        self.assertIn(f"]({page})", section)
        instructions = (ROOT / "Companion/Linux/docs/INSTALL.md").read_text(encoding="utf-8")
        for asset in handoff.PACKAGES | {handoff.SUMS}:
            self.assertIn(page.replace("/tag/", "/download/") + "/" + asset, instructions)

    def test_preserve_bytes_and_previous_stage(self):
        out = handoff.stage("1.2.3", self.src, self.root)
        for file in self.src.iterdir():
            self.assertEqual(file.read_bytes(), (out / file.name).read_bytes())
        with self.assertRaises(FileExistsError):
            handoff.stage("1.2.3", self.src, self.root)

    def test_changed_package_and_replaced_checksums(self):
        name = sorted(handoff.PACKAGES)[-1]
        package = self.src / name
        old = hashlib.sha256(package.read_bytes()).hexdigest()
        package.write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "mismatch"):
            handoff.stage("1.2.3", self.src, self.root)
        self.assertEqual(list((self.root / "dist").iterdir()), [])
        self.sums.write_text(self.sums.read_text().replace(old, hashlib.sha256(b"changed").hexdigest()))
        with self.assertRaisesRegex(ValueError, "reviewed"):
            handoff.stage("1.2.3", self.src, self.root)

    def test_extras_missing_files_and_untrusted_paths(self):
        extra = self.src / "unreviewed"
        extra.touch()
        with self.assertRaises(ValueError):
            handoff.stage("1.2.3", self.src, self.root)
        extra.unlink()
        rows = self.sums.read_text().splitlines()
        for invalid in (rows[:-1], rows + rows[:1], [rows[0].replace("  ", "  ../")] + rows[1:]):
            self.sums.write_text("\n".join(invalid))
            with self.assertRaises(ValueError):
                handoff.stage("1.2.3", self.src, self.root)
        self.sums.unlink()
        with self.assertRaises(ValueError):
            handoff.stage("1.2.3", self.src, self.root)
        with self.assertRaises(ValueError):
            handoff.stage("../1.2.3", self.src, self.root)


if __name__ == "__main__":
    unittest.main()
