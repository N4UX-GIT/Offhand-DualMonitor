"""Find English prose that may need a translator's review in Offhand's Lua catalogs.

Install the optional Python package with "python -m pip install lingua-language-detector".
Run "python scripts/check-locale-language.py --setup-only" for the setup flows or
"python scripts/check-locale-language.py --locale frFR" for one complete catalog.
The audit runs locally. It prints findings for review and exits successfully even
when it finds candidates. Short labels and mixed-language text may go undetected.
"""

import argparse
from functools import lru_cache
from pathlib import Path
import re
import shutil
import subprocess
import sys


ROOT = Path(__file__).resolve().parent.parent
LOCALES = sorted(path.stem for path in (ROOT / "Locales").glob("*.lua") if path.stem != "enUS")
SETUP_PREFIXES = (
    "ONBOARD_", "WIZARD_", "SETUP_", "MANUAL_DRAG_", "QUICK_", "STEP_", "CHARACTER_SETUP_", "IDENTIFY_", "RECOVERY_", "HUD_FAILURE_",
)
SETUP_HELP = {
    "HELP_WELCOME_BODY", "HELP_SETUP_BODY", "HELP_COMPANION_BODY", "HELP_RECOVERY_BODY", "HELP_EDIT_MODE_BODY",
    "HELP_COLD_LAUNCH_BODY", "POPUP_CONFIRM_EXISTING_WINDOW_TEXT",
}

# Run the same English-first load order as the addon, including later overrides.
READ_CATALOGS = """
for _, locale in ipairs(arg) do
    GetLocale = function() return locale end
    local addon = {}
    assert(loadfile("Locales/enUS.lua"))("Offhand", addon)
    if locale ~= "enUS" then
        assert(loadfile("Locales/" .. locale .. ".lua"))("Offhand", addon)
    end
    for key, value in pairs(addon.L) do
        assert(type(value) == "string")
        io.write(locale, "\\0", key, "\\0", value, "\\0")
    end
end
"""

# Leave translated words around visible English controls available to the detector.
EXTERNAL_TERMS = re.compile(
    r"\b(?:Keep the window you are using in front|Copy Display Diagnostics|"
    r"Span WoW Now|Restore Window|Microsoft Store|Offhand Companion|"
    r"World of Warcraft|Mainhand|Offhand|WoW|Companion|FancyZones|PowerToys)\b",
    re.IGNORECASE,
)
MARKUP = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|https?://\S+|/[a-zA-Z]\w*|%[-+0-9.]*[sdifx%]")
ENGLISH_WORD = re.compile(
    r"\b(?:a|an|the|you|your|this|these|that|those|can|cannot|could|does|will|with|without|"
    r"and|when|after|before|while|then|only|is|are|has|have|from|to|choose|click|"
    r"window|screen|settings|use|close|open|press|saved)\b",
    re.IGNORECASE,
)


def dictionaries(lua, locales):
    result = subprocess.run(
        [lua, "-", "enUS", *locales], input=READ_CATALOGS.encode("ascii"),
        cwd=ROOT, capture_output=True, check=False,
    )
    if result.returncode:
        message = result.stderr.decode("utf-8", errors="replace").strip()
        raise ValueError(f"Could not load Lua catalogs with {lua}. {message}")
    fields = result.stdout.decode("utf-8").split("\0")
    if fields.pop() or len(fields) % 3:
        raise ValueError("Lua returned an incomplete locale catalog.")
    entries = {locale: {} for locale in ["enUS", *locales]}
    for index in range(0, len(fields), 3):
        locale, key, value = fields[index:index + 3]
        entries[locale][key] = value
    return entries


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--locale", choices=LOCALES, action="append", help="limit review to this translation (repeatable)")
    parser.add_argument("--setup-only", action="store_true", help="check setup, wizard, and related help text")
    parser.add_argument("--lua", help="path or name of the Lua executable (defaults to lua5.1 or lua)")
    args = parser.parse_args()
    lua = shutil.which(args.lua) if args.lua else shutil.which("lua5.1") or shutil.which("lua")
    if not lua:
        if args.lua:
            parser.error(f"Lua executable not found: {args.lua}")
        parser.error("Lua 5.1 is required to read the catalogs. Install it or supply --lua PATH.")
    try:
        from lingua import Language, LanguageDetectorBuilder
    except ImportError:
        parser.error("Install the optional detector with: python -m pip install lingua-language-detector")

    locales = list(dict.fromkeys(args.locale or LOCALES))
    try:
        entries = dictionaries(str(Path(lua).resolve()), locales)
    except (OSError, ValueError) as error:
        parser.error(str(error))

    detector = LanguageDetectorBuilder.from_languages(
        Language.ENGLISH, Language.GERMAN, Language.FRENCH, Language.ITALIAN,
        Language.SPANISH, Language.PORTUGUESE, Language.RUSSIAN, Language.CHINESE, Language.KOREAN,
    ).with_low_accuracy_mode().build()

    @lru_cache(maxsize=8192)
    def likely_english(text):
        return detector.compute_language_confidence(text, Language.ENGLISH) >= 0.9

    for locale in locales:
        count = 0
        for key, value in sorted(entries[locale].items()):
            if args.setup_only and not (key.startswith(SETUP_PREFIXES) or key in SETUP_HELP):
                continue
            source_lines = set(entries["enUS"].get(key, "").splitlines())
            for line in value.splitlines():
                cleaned = EXTERNAL_TERMS.sub(" ", MARKUP.sub(" ", line))
                if len(re.findall(r"\b[a-zA-Z]+\b", cleaned)) < 4:
                    continue
                if line in source_lines:
                    reason = "matches English"
                elif ENGLISH_WORD.search(cleaned) and likely_english(cleaned):
                    reason = "likely English"
                else:
                    continue
                print(f"{locale} {key} [{reason}] {line}")
                count += 1
        print(f"{locale}: {count} line(s) flagged for review")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
