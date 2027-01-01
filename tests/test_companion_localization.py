"""Verify the Windows resources against Companion source and in-game setup labels."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP = ROOT / "Companion"
LOCALES = APP / "Locales"
LITERAL = r'("(?:[^"\\]|\\.)*")'
TOKEN = re.compile(r"\{\d[^}]*\}|/(?:offhand(?: [a-z]+)?|reload|oh)\b", re.ASCII)


def unique_keys(pairs):
    result = {}
    for key, text in pairs:
        if key in result:
            raise ValueError(f"Duplicate translation for {key!r}")
        result[key] = text
    return result


class CompanionLocalization(unittest.TestCase):
    def test_resources(self):
        game = {f.stem for f in (ROOT / "Locales").glob("*.lua")}
        self.assertEqual({f.stem for f in LOCALES.glob("*.json")}, game - {"enUS"})
        lines = (LOCALES / "resources.rsp").read_text().splitlines()
        self.assertCountEqual(lines, [rf"/resource:Locales\{code}.json,Offhand.Locale.{code}"
                                      for code in game - {"enUS"}])
        self.assertIn(r"@Locales\resources.rsp", (APP / "build.bat").read_text(encoding="utf-8-sig"))
        source = (APP / "Source/Program.cs").read_text(encoding="utf-8-sig")
        codes = source.split("string[] Codes = {", 1)[1].split("};", 1)[0]
        self.assertCountEqual(re.findall(LITERAL, codes), [json.dumps(code) for code in game])

    def test_catalogs(self):
        source = "\n".join(f.read_text(encoding="utf-8-sig") for f in (APP / "Source").glob("*.cs"))
        keys = {json.loads(s) for s in re.findall(r'Loc\.T\(' + LITERAL + r'\)', source)}
        keys.update(json.loads(s) for s in re.findall(r'CreateCardPanel\([^"\n]*' + LITERAL + r'\)', source))
        keys.update(json.loads(s) for s in re.findall(r'\bbutton\(' + LITERAL + r',\(\)=>', source))
        self.assertIn("Span WoW Now", keys)
        for f in sorted(LOCALES.glob("*.json")):
            with self.subTest(locale=f.stem):
                catalog = json.loads(f.read_text(encoding="utf-8"), object_pairs_hook=unique_keys)
                self.assertEqual(keys, set(catalog))
                for key, value in catalog.items():
                    self.assertTrue(value.strip(), key)
                    self.assertNotRegex(value, r"⁂|<unk>|�", key)
                    self.assertCountEqual(TOKEN.findall(key), TOKEN.findall(value), key)
                    self.assertEqual(key.count("\n"), value.count("\n"), key)
                    self.assertEqual(key.startswith(" "), value.startswith(" "), key)
                    self.assertEqual(key.endswith(" "), value.endswith(" "), key)
                game = (ROOT / "Locales" / (f.stem + ".lua")).read_text(encoding="utf-8-sig")
                for game_key, source_fragment in [
                    ("ONBOARD_USE_COMPANION", "For first-time setup, type /offhand guide"),
                    ("ONBOARD_USE_COMPANION", "1. Enter the world"),
                    ("ONBOARD_ALREADY_INSTALLED", "1. Enter the world"),
                    ("ONBOARD_RELOAD_UI", "In the WoW setup guide"),
                    ("START_MAP_CONFIRM", "5. Return to the open WoW guide"),
                    ("START_FULL", "5. Return to the open WoW guide"),
                    ("ONBOARD_RELOAD_UI", "5. Return to the open WoW guide"),
                    ("QUICK_CONFIRM", "5. Return to the open WoW guide"),
                    ("QUICK_ADJUST", "5. Return to the open WoW guide"),
                ]:
                    label = re.search(r'^L(?:\["' + game_key + r'"\]|\.' + game_key +
                                      r')\s*=\s*"(.+?)"\s*$', game, re.M)[1]
                    message, = [value for key, value in catalog.items() if key.startswith(source_fragment)]
                    self.assertIn(label, message)
                self.assertIn(catalog["Swap screens"], next(v for k, v in catalog.items() if k.startswith("Setup opens first.")))
                for step, controls in {
                    "2. Identify your screens": ["Identify Displays", "System Status"],
                    "3. Select your displays": ["Span displays", "Mainhand (game)", "Single-display 32:9 split", "Game side"],
                    "4. Apply the span": ["Span WoW Now"],
                }.items():
                    message, = [v for k, v in catalog.items() if k.startswith(step)]
                    for control in controls:
                        self.assertIn(catalog[control], message)


if __name__ == "__main__":
    unittest.main()
