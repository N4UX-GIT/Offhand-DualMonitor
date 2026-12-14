import hashlib
import importlib.util
import subprocess
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
LINUX_VERSION = (ROOT / "Release/Linux/approved.txt").read_text(encoding="ascii").strip()
spec = importlib.util.spec_from_file_location("handoff", ROOT / "scripts/stage-linux-companion.py")
handoff = importlib.util.module_from_spec(spec)
spec.loader.exec_module(handoff)
spec = importlib.util.spec_from_file_location("sync", ROOT / "scripts/sync-linux-downloads.py")
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)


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
        download = "https://github.com/N4UX-GIT/Offhand-DualMonitor/raw/refs/heads/linux-downloads/"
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
        self.assertNotIn("/releases/latest", section)
        instructions = (ROOT / "Companion/Linux/docs/INSTALL.md").read_text(encoding="utf-8")
        for asset in handoff.PACKAGES | {handoff.SUMS}:
            self.assertEqual(section.count(f"]({download}{asset})"), 1, asset)
            self.assertEqual(instructions.count(f"curl -fLO {download}{asset} "),
                             5 if asset == handoff.SUMS else 1, asset)
        self.assertNotIn("/releases/download/linux-companion-v", instructions)

    def test_approval_binds_the_build_to_one_manifest(self):
        (self.root / sync.APPROVAL).write_text("1.2.3\n")
        build = self.root / sync.BUILD
        build.parent.mkdir(parents=True)
        self.src.rename(build)
        tag, expected = sync.approved(self.root)
        self.assertEqual(tag, "linux-companion-v1.2.3")
        self.assertEqual(set(expected), handoff.PACKAGES | {handoff.SUMS})
        (build / "offhand-companion_all.deb").write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "Unreviewed"):
            sync.approved(self.root)

    def test_release_must_be_published_complete_and_exact(self):
        tag, expected = sync.approved(ROOT)
        assets = [dict(name=name, size=123, state="uploaded", digest="sha256:" + digest,
                       browser_download_url=f"{handoff.DOWNLOADS}/{tag}/{name}")
                  for name, digest in expected.items()]
        valid = dict(tag_name=tag, draft=False, published_at="2026-12-14", assets=assets)
        for preview in (True, False):
            sync.verify_release(tag, expected, dict(valid, prerelease=preview))
        for change in (dict(tag_name="v2.1.5"), dict(draft=True), dict(published_at=None),
                       dict(assets=assets[:-1]), dict(assets=assets + assets[:1])):
            with self.assertRaises(ValueError):
                sync.verify_release(tag, expected, {**valid, **change})
        for change in (dict(state="new"), dict(size=0), dict(digest=None),
                       dict(digest="sha256:" + "0" * 64), dict(browser_download_url="wrong")):
            with self.assertRaises(ValueError):
                sync.verify_release(tag, expected, dict(valid, assets=[{**assets[0], **change}, *assets[1:]]))

    def test_ignores_other_versions_and_blocks_missing_assets(self):
        with patch.object(sync, "api") as request:
            sync.sync(True, "linux-companion-v999.9.9")
            request.assert_not_called()
            tag, _ = sync.approved(ROOT)
            request.return_value = dict(tag_name=tag, draft=False, published_at="today", assets=[])
            with self.assertRaises(ValueError):
                sync.sync(True, tag)
            request.assert_called_once_with("releases/tags/" + tag)

    def test_publish_advances_one_ref_after_verification(self):
        with patch.object(sync, "api") as request, patch.object(sync.time, "sleep"):
            request.side_effect = [
                {"object": {"sha": "prior"}}, {"tree": {"sha": "old-tree"}},
                {"sha": "verified-tree"}, {"sha": "next"}, {},
                {"object": {"sha": "main"}}, {"object": {"sha": "next"}}]
            sync.promote("linux-companion-v1.2.3", "packages", "main")
            calls = request.call_args_list
            self.assertEqual(calls[2].args[1]["base_tree"], "packages")
            self.assertEqual(calls[3].args[1]["parents"], ["prior"])
            self.assertEqual(calls[-3].args[0], "check-runs")
            self.assertEqual(calls[-3].args[1]["head_sha"], "next")
            self.assertEqual(calls[-1].args, ("git/refs/heads/linux-downloads",
                                             {"sha": "next", "force": False}, "PATCH"))

    def test_only_pending_verification_retries_the_same_update(self):
        main = {"object": {"sha": "main"}}
        pending = subprocess.CalledProcessError(
            1, "gh", stderr=f'Required status check "{sync.CHECK}" is expected.')
        with patch.object(sync, "api") as request, patch.object(sync.time, "sleep"):
            request.side_effect = [main, pending, main, {"object": {"sha": "next"}}]
            sync.advance("next", "main")
            self.assertEqual(request.call_args_list[1], request.call_args_list[3])
            request.side_effect = [main, pending] * 5
            with self.assertRaisesRegex(ValueError, "in time"):
                sync.advance("next", "main")
            request.side_effect = [main, subprocess.CalledProcessError(1, "gh", stderr="Not a fast forward")]
            with self.assertRaises(subprocess.CalledProcessError):
                sync.advance("next", "main")

    def test_idempotent_and_stale_promotions_do_not_move_branch(self):
        with patch.object(sync, "api") as request, patch.object(sync.time, "sleep"):
            start = [{"object": {"sha": "prior"}}, {"tree": {"sha": "same"}}]
            request.side_effect = [*start, {"sha": "same"}]
            sync.promote("linux-companion-v1.2.3", "packages", "main")
            request.side_effect = [*start, {"sha": "changed"}, {"sha": "next"}, {},
                                   {"object": {"sha": "different-main"}}]
            with self.assertRaisesRegex(ValueError, "stale"):
                sync.promote("linux-companion-v1.2.3", "packages", "main")
            self.assertFalse(any(c.args[0].startswith("git/refs/") for c in request.call_args_list))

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
