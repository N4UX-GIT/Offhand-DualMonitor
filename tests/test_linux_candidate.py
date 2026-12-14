"""Exercise the Linux branch handoff in a temporary Git repository."""
import base64
import importlib.util
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("candidate", Path(__file__).resolve().parents[1] /
                                               "scripts/linux-candidate.py")
candidate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(candidate)


class LinuxCandidate(unittest.TestCase):
    def write(self, name, data):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)

    def commit(self, message):
        candidate.git("add", ".")
        candidate.git("-c", "user.name=QA", "-c", "user.email=qa@example.invalid",
                      "-c", "commit.gpgsign=false", "commit", "-qm", message)
        return candidate.git("rev-parse", "HEAD").decode().strip()

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name) / "repo"
        self.root.mkdir()
        root = patch.object(candidate, "ROOT", self.root)
        root.start()
        self.addCleanup(root.stop)
        candidate.git("init", "-q")
        candidate.git("config", "core.autocrlf", "false")
        self.write(candidate.APPROVAL, b"0.9.0\n")
        self.write(candidate.VERSION, b'__version__ = "0.9.0"\n')
        self.write(candidate.ARCH, b"pkgver=0.9.0\n")
        self.write("Release/Linux/v0.9.0/SHA256SUMS.txt", b"original\n")
        self.base = self.commit("approved")
        self.write(candidate.SOURCE + "offhand_companion/test.py", b"update")
        self.source = self.commit("source only")
        self.packages = self.root.parent / "packages"
        self.packages.mkdir()
        for name in candidate.handoff.PACKAGES:
            (self.packages / name).write_bytes(b"\x00\xff" + name.encode())

    def test_version_selection(self):
        self.assertEqual(candidate.next_version("0.9.9", "0.9.9"), "0.9.10")
        self.assertEqual(candidate.next_version("0.9.9", "1.0.0"), "1.0.0")
        for invalid in ("0.8.0", "0.9.01", "../2.0.0", "0.9.2\nother", "0.9.2;exit"):
            with self.assertRaises(ValueError):
                candidate.next_version("0.9.0", invalid)

    def test_source_only_then_review_and_stale_source(self):
        self.assertIsNone(candidate.plan(self.base, self.base))
        version = candidate.plan(self.base, self.source)
        self.assertEqual(version, "0.9.1")
        with self.assertRaises(ValueError):
            candidate.check(self.base, self.source)
        changes = candidate.prepare(self.source, version, self.packages)
        for name, data in changes.items():
            self.write(name, data)
        ready = self.commit("generated files")
        candidate.check(self.base, ready)
        self.assertEqual(candidate.plan(self.base, ready), version)
        self.assertEqual(candidate.prepare(ready, version, self.packages), {})
        build = self.root / candidate.SOURCE / "Build"
        candidate.handoff.stage(version, build, self.root)
        self.assertEqual(candidate.read(ready, "Release/Linux/v0.9.0/SHA256SUMS.txt"), b"original\n")
        self.assertEqual(candidate.read(ready, candidate.ARCH), b"pkgver=0.9.1\n")
        self.write(candidate.SOURCE + "offhand_companion/test.py", b"another change")
        with self.assertRaisesRegex(ValueError, "stale"):
            candidate.check(self.base, self.commit("later push"))
        self.write("Release/Linux/v0.9.0/SHA256SUMS.txt", b"unexpected change")
        with self.assertRaisesRegex(ValueError, "preserve older versions"):
            candidate.check(self.base, self.commit("overwritten history"))

    def test_does_not_replace_reviewed_versions(self):
        self.write("Release/Linux/v0.9.1/SHA256SUMS.txt", b"already used")
        prior = self.commit("previous version retained after rollback")
        with self.assertRaisesRegex(ValueError, "already reviewed"):
            candidate.plan(prior, self.source, rehearsal=True)

    def test_missing_empty_or_unexpected_files(self):
        file = self.packages / "other"
        file.write_bytes(b"no")
        with self.assertRaises(ValueError):
            candidate.prepare(self.source, "0.9.1", self.packages)
        file.unlink()
        file = next(self.packages.iterdir())
        file.write_bytes(b"")
        with self.assertRaises(ValueError):
            candidate.prepare(self.source, "0.9.1", self.packages)
        file.unlink()
        with self.assertRaises(ValueError):
            candidate.prepare(self.source, "0.9.1", self.packages)

    def test_commit_targets_only_expected_head_and_branch(self):
        updates = candidate.prepare(self.source, "0.9.1", self.packages)
        with patch.object(candidate, "os", environ={"GITHUB_RUN_ID": "1"}), \
                patch.object(subprocess, "check_output", return_value=
                             b'{"data":{"createCommitOnBranch":{"commit":{"url":"simulated"}}}}') as call:
            candidate.commit_changes(self.source, "0.9.1", updates)
            payload = json.loads(call.call_args.kwargs["input"])["variables"]["input"]
        self.assertEqual(payload["expectedHeadOid"], self.source)
        self.assertEqual(payload["branch"]["branchName"], "linux/develop")
        self.assertEqual({item["path"]: base64.b64decode(item["contents"])
                          for item in payload["fileChanges"]["additions"]}, updates)
        self.assertEqual(len(updates), 11)
