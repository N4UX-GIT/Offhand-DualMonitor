import hashlib
import importlib.util
import json
import unittest
from pathlib import Path
from unittest.mock import patch


root = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("openmap_replay", root / "scripts/test-openmap-providers.py")
replay = importlib.util.module_from_spec(spec)
spec.loader.exec_module(replay)


class OpenMapProviderChecks(unittest.TestCase):
    def test_published_forever_update_needs_review(self):
        def entry(tag, flavor, prerelease=False):
            return {"tag_name": tag, "draft": False, "prerelease": prerelease,
                    "assets": [{"name": f"OpenMap-{tag}-{flavor}.zip"}]}

        tested = json.loads((root / "tests/compatibility/forever-workspace-restart.json").read_text(
            encoding="utf-8"))["openmap_provider"]["version"]
        releases = [entry("unreviewed", "forever", True), entry("other", "retail"), entry(tested, "forever")]
        with patch.object(replay, "fetch", return_value=json.dumps(releases).encode()):
            replay.check_published_release()
        releases.insert(0, entry("new-stable", "forever"))
        with patch.object(replay, "fetch", return_value=json.dumps(releases).encode()):
            with self.assertRaisesRegex(ValueError, "new-stable"):
                replay.check_published_release()
            with patch("builtins.print") as report:
                replay.check_published_release(warn_only=True)
                self.assertIn("::warning::OpenMap new-stable", report.call_args.args[0])
                with patch.dict(replay.REVIEWED, {"new-stable": ("reviewed", "digest")}):
                    replay.check_published_release(warn_only=True)
                    self.assertIn("::notice::OpenMap new-stable", report.call_args.args[0])
                    with self.assertRaisesRegex(ValueError, "new-stable"):
                        replay.check_published_release()

    def test_changed_source_is_rejected_before_lua_runs(self):
        reviewed = {"example": ("revision", hashlib.sha256(b"reviewed source").hexdigest())}
        with patch.object(replay, "REVIEWED", reviewed), patch("sys.argv", ["test-openmap-providers.py"]), \
                patch.object(replay, "fetch", return_value=b"changed source"), \
                patch.object(replay.subprocess, "run") as launch:
            with self.assertRaisesRegex(ValueError, "reviewed SHA-256"):
                replay.main()
            launch.assert_not_called()
