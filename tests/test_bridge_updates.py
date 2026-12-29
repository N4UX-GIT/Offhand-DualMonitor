import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/bridge_updates.py"
spec = importlib.util.spec_from_file_location("bridge_updates", SCRIPT)
updates = importlib.util.module_from_spec(spec)
spec.loader.exec_module(updates)


class UpdateTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "AddOns"
        self.module = self.root / "Chattynator"
        self.toc = self.module / "Chattynator.toc"
        self.source = self.module / "Display/Main.lua"
        self.source.parent.mkdir(parents=True)
        self.toc.write_bytes(b"## Version: 250\nDisplay/Main.lua\n")
        self.source.write_bytes(b"error('must not execute')\n")
        self.base = updates.inventory(self.root)

    def changes(self):
        return list(updates.changes(self.base, updates.inventory(self.root)))

    def test_packaging_and_metadata(self):
        self.source.write_bytes(b"\xef\xbb\xbferror('must not execute')\r\n")
        self.assertEqual(self.changes(), [])
        self.toc.write_bytes(b"## Version: 252\r\nDisplay/Main.lua\r\n")
        self.assertEqual(self.changes()[0]["reasons"], ["metadata only"])
        self.toc.write_bytes(b"## Version: 252\nother.lua\n")
        self.assertEqual(self.changes()[0]["groups"], ["manifests"])

    def test_same_version_change_and_addition(self):
        self.source.write_text("return false")
        self.assertEqual(self.changes()[0]["groups"], ["window and handler"])
        self.source.unlink()
        (self.module / "extra.xml").write_text("<Ui/>")
        self.assertEqual(self.changes()[0]["groups"], ["other sources", "window and handler"])

    def test_mixed_and_partial(self):
        name = "EllesmereUIChat"
        folder = self.root / name
        folder.mkdir()
        (folder / (name + ".toc")).write_text("## Version: 10.2.6")
        self.assertIn("missing or mismatched core", self.changes()[0]["reasons"])
        core = self.root / "EllesmereUI"
        core.mkdir()
        (core / "EllesmereUI.toc").write_text("## Version: 10.2.5")
        self.assertIn("missing or mismatched core", self.changes()[1]["reasons"])
        (core / "EllesmereUI.toc").write_text("## Version: 10.2.6")
        self.assertEqual(self.changes()[1]["reasons"], ["new provider"])

    def test_metadata_and_optional_module(self):
        self.toc.write_text("## Version: 250\n## Version: 251")
        self.assertIn("missing or ambiguous version", self.changes()[0]["reasons"])
        self.assertEqual(list(updates.changes(self.base, {})), [])

    def test_strict_and_snapshot(self):
        destination = self.root.parent / "new.json"

        def run(*args):
            return subprocess.run([sys.executable, SCRIPT, self.root, *args], capture_output=True).returncode

        self.assertEqual(run("--snapshot", self.root / "reject.json"), 2)
        self.assertEqual(run("--snapshot", destination), 0)
        self.assertEqual(run("--snapshot", destination), 2)
        self.assertEqual(run("--strict", "--baseline", destination), 0)
        self.source.unlink()
        self.assertEqual(run("--strict", "--baseline", destination), 1)
        self.assertEqual(run("--baseline", destination), 0)

    def test_every_folder_and_new_alias(self):
        paths = updates.catalog()
        for path in updates.BRIDGES.iterdir():
            if path.is_dir() and path.name != "Shared":
                self.assertIn(path.name, paths[path.name.casefold()])
        temp = self.root.parent / "Bridges"
        new = temp / "NewFeature"
        new.mkdir(parents=True)
        (new/"Bridge.lua").write_text('Shared.Start("NewFeature", bridge, fitter, {"New-Windows"})')
        catalog = updates.catalog(temp)
        self.assertEqual(updates.family("NewFeature_Child",catalog),{"NewFeature"})
        self.assertEqual(updates.family("New-Windows",catalog),{"NewFeature"})

    def test_same_version_update_across_the_tree(self):
        folders = [p.name for p in updates.BRIDGES.iterdir() if p.is_dir() and p.name != "Shared"]
        for name in folders:
            module = self.root / name
            module.mkdir(exist_ok=True)
            (module / (name + ".toc")).write_text("## Version: 1\n")
            (module / "Example.lua").write_text("return 1")
        original = updates.inventory(self.root)
        self.assertEqual(set(folders) - original.keys(), set())
        for name in folders:
            (self.root / name / "Example.lua").write_text("error('never execute')")
        findings = list(updates.changes(original, updates.inventory(self.root)))
        self.assertEqual({f["module"] for f in findings if "source" in f["reasons"]}, set(folders))

    def test_new_version_dependencies_need_review(self):
        # A new metadata dependency could block a harmless update. Require a
        # feature-specific justification and tests before extending this list.
        import re
        reviewed = {
            "Baganator/Bags.lua", "Chattynator/Bridge.lua",
            "DefaultUIPlusPlus/Bridge.lua", "DefaultUIPlusPlus/Layout.lua",
            "EllesmereUI/Layout.lua", "EllesmereUI/Scale.lua", "ElvUI/Editor.lua",
            "Formwise/Bridge.lua", "Leatrix/Maps.lua", "MapUtils/Bridge.lua",
            "OpenMap/Contract.lua", "Shared/HUDProfiles.lua", "Shared/WrathActionBars.lua",
        }
        gate = re.compile(r"""\bGetAddOnMetadata\b|\b\w*version\s*[~=]=\s*["']v?\d""", re.I)
        for path in updates.BRIDGES.rglob("*.lua"):
            if gate.search(path.read_text(encoding="utf-8-sig")):
                self.assertIn(path.relative_to(updates.BRIDGES).as_posix(), reviewed,
                              "Prefer capability checks. Document any necessary version gate.")

    def test_legacy_manifest_and_extra_suite(self):
        for name in ("Guidelime","EllesmereUIFuturePanel"):
            folder = self.root/name
            folder.mkdir()
            (folder/(name+"-Camelot.toc")).write_text("## Version: 1\n")
            (folder/(name+"-Wrath.toc")).write_text("## Version: 2\n")
        self.assertEqual(updates.inventory(self.root)["Guidelime"]["version"],"1")
        self.assertIn("missing or mismatched core",self.changes()[0]["reasons"])

    def test_observations_never_replace_review(self):
        import json
        path = updates.BASELINE.with_name("bridge-observations.json")
        self.assertFalse(set(json.loads(path.read_text())) & set(json.loads(updates.BASELINE.read_text())))

    def test_publisher_check(self):
        spec = importlib.util.spec_from_file_location("watch",SCRIPT.with_name("watch_bridge_updates.py"))
        watch = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(watch)
        seen=[]
        def files(project):
            seen.append(project)
            if project==1:
                raise OSError()
            return [dict(projectId=project, releaseType=1, gameVersionTypeIds=[88568],
                         dateCreated="2026-12-28", id=100),
                    dict(projectId=project, releaseType=1, gameVersionTypeIds=[123],
                         dateCreated="2026-12-29", id=101)]
        def beta(project):
            return [dict(projectId=project, releaseType=2, gameVersionTypeIds=[88568],
                         dateCreated="2026-12-30", id=103)]
        beta_project = {"beta": {"project": 10, "file": 103}}
        self.assertEqual(watch.check(beta_project, beta), 2)
        beta_project["beta"]["includeBeta"] = True
        self.assertEqual(watch.check(beta_project, beta), 0)
        projects={"old":{"project":2,"file":100}}
        self.assertEqual(watch.check(projects, files),0)
        projects["new"]={"project":3,"file":99}
        self.assertEqual(watch.check(projects,files),1)
        projects["down"]={"project":1,"file":1}
        self.assertEqual(watch.check(projects,files),2)
        self.assertEqual(seen[-3:],[1,3,2])
