"""Synthetic source checks for the offline EllesmereUI audit."""
import importlib.util
from pathlib import Path
import tempfile
import unittest

path = Path(__file__).resolve().parents[1] / "scripts" / "audit-ellesmere-anchors.py"
spec = importlib.util.spec_from_file_location("audit_ellesmere", path)
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class AnchorAudit(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.core = self.addon("EllesmereUI")
        self.source = self.core / "Main.lua"
        self.source.write_text("""-- foo:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
--[[ point = 'CENTER'
]]
foo:SetPoint(
 'BOTTOM', UIParent, 'TOP', 0, -125)
local default = { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 }
bar:SetPoint("CENTER", holder, "CENTER", 0, 0)
""", encoding="utf-8")

    def addon(self, name, manifest="Main.lua", mode="standard,camelot"):
        folder = self.root / name
        folder.mkdir()
        (folder / (name + ".toc")).write_text(
            "## Version: 10.2.5\n## Interface: 16001\n## AllowLoadGameType: " + mode + "\n" + manifest,
            encoding="utf-8")
        return folder

    def test_literal_triage(self):
        self.assertEqual([(n, kind) for n, kind, _ in audit.anchors(audit.read(self.source))],
                         [(4, "call"), (6, "default")])

    def test_manifest_selection(self):
        self.addon("EllesmereUIFriends", mode="standard")
        folder = self.addon("EllesmereUIExample")
        (folder / "EllesmereUIExample_Camelot.toc").write_text(
            "## Interface: 16001\n## Version: 10.2.5\nLibs\\Foo.lua\n"
            "Retail.lua [AllowLoadGameType standard]\nGame.lua [AllowLoadGameType camelot]\n",
            encoding="utf-8")
        (folder / "Game.lua").write_text("", encoding="utf-8")
        found = audit.inventory(self.root)
        self.assertEqual(sorted(found), ["EllesmereUI", "EllesmereUIExample"])
        self.assertEqual(found["EllesmereUIExample"]["files"], 1)

    def test_same_count_drift_and_versions(self):
        before = audit.inventory(self.root)
        self.source.write_text(audit.read(self.source).replace("-125", "-140"), encoding="utf-8")
        edited = audit.inventory(self.root)
        self.assertEqual(list(audit.changes(before, edited)), ["Review EllesmereUI (sha256)"])
        toc = self.core / "EllesmereUI.toc"
        toc.write_text(audit.read(toc).replace("10.2.5", "10.2.6"), encoding="utf-8")
        self.assertIn("version", next(audit.changes(edited, audit.inventory(self.root))))

    def test_added_and_missing(self):
        before = audit.inventory(self.root)
        self.addon("EllesmereUINew", manifest="")
        after = audit.inventory(self.root)
        self.assertTrue(next(audit.changes(before, after)).startswith("New module"))
        self.assertTrue(next(audit.changes(after, before)).startswith("Missing"))
        self.assertEqual(list(audit.changes(after, after)), [])

    def test_missing_and_unreviewed_inputs(self):
        self.source.unlink()
        with self.assertRaises(FileNotFoundError):
            audit.inventory(self.root)
        self.source.touch()
        self.addon("EllesmereUINew", manifest="..\\Elsewhere.lua")
        with self.assertRaises(ValueError):
            audit.inventory(self.root)


if __name__ == "__main__":
    unittest.main()
