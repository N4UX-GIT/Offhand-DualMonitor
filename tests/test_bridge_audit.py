import importlib.util
from pathlib import Path
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("bridge_audit", ROOT / "scripts/audit-addon-bridges.py")
audit = importlib.util.module_from_spec(spec)
spec.loader.exec_module(audit)


class BridgeAudit(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.path = self.root / "Bridges/Sample/Bridge.lua"
        self.path.parent.mkdir(parents=True)
        self.test = self.root / "tests/sample.lua"
        self.test.parent.mkdir()
        self.test.write_text('client.Load("Bridges/Sample/Bridge.lua")')
        self.toc = self.root / "Offhand.toc"
        self.toc.write_text("\n".join((*audit.ORDER, "Bridges/Sample/Bridge.lua")))
        self.base = 'local fitter = Shared.NewAnchorFitter({})\nShared.Start("Sample", bridge, fitter)\n'

    def errors(self, text):
        self.path.write_text(text)
        # Keep the fixture small and use the real reviewed implementation.
        helper = self.root / audit.ORDER[-1]
        helper.parent.mkdir(exist_ok=True)
        helper.write_bytes((ROOT / audit.ORDER[-1]).read_bytes())
        return "\n".join(audit.audit(self.root)[1])

    def test_supported_paths(self):
        for source in (self.base, 'API.RegisterBridge("Sample", bridge)',
                       'API.RegisterAddonData("Sample", {})',
                       self.base + 'Shared.NewOwnedFitter("Sample", {})',
                       self.base + '--[[ f:SetPoint() ]]\nlocal label = "f:SetPoint()"'):
            with self.subTest(source=source):
                self.assertEqual("", self.errors(source))

    def test_data_with_active_bridge(self):
        data = 'API.RegisterAddonData("Sample", {})\nC_Timer.After(1, settle)\n'
        self.assertEqual("", self.errors(data + 'Shared.Start("Sample", bridge)'))
        self.assertIn("data declarations", self.errors(data + 'Shared.Start("Other", bridge)'))

    def test_bypass(self):
        for change, message in (
            ("frame:ClearAllPoints()", "direct anchor"),
            ("pcall(bridge.Refresh, bridge)", "direct refresh"),
            ("h.FitPaddedWindow(frame, state, m)", "options fitter owner"),
            ("pcall(frame.SetPoint, frame)", "direct anchor"),
            ('bridge:Refresh("load")', "direct refresh"),
            ("Shared.NewAnchorFitter({})", "primary fitter"),
            ('Shared.NewOwnedFitter("Wrong", {})', "guard owner"),
            ('API.PlaceBridgeWindow(who, "panel", frame, point)', "literal owner"),
            ("Shared.NewRectFitter({})", "rect fitter owner"),
            ("API.RegisterGeometryCallback(bridge, f)", "geometry callback"),
        ):
            with self.subTest(change=change):
                self.assertIn(message, self.errors(self.base + change))
        self.assertIn("no recognized registration", self.errors('-- Shared.Start("Sample", bridge)'))
        self.assertIn("protected startup", self.errors(self.base.replace("Shared.Start", "Shared.Register")))
        self.assertIn("data declarations", self.errors('API.RegisterAddonData("Sample", {})\nCreateFrame("Frame")'))

    def test_manifest_and_fixture(self):
        self.test.write_text("-- Bridges/Sample/Bridge.lua")
        self.assertIn("Lua regression", self.errors(self.base))
        self.toc.write_text("\n".join(reversed(audit.ORDER)))
        errors = self.errors(self.base)
        self.assertIn("in order", errors)
        self.assertIn("missing bridge", errors)

    def test_report(self):
        report, errors = audit.audit(ROOT)
        self.assertFalse(errors, errors)
        self.assertEqual(report, (ROOT / audit.REPORT).read_text(encoding="utf-8"))
