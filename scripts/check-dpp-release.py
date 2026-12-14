"""Compare publisher metadata with Offhand's reviewed Forever adapter. CI only."""
import argparse
from pathlib import Path
import re
from urllib.request import urlopen

SITE = "https://www.defaultui.dev/"
ADAPTER = Path(__file__).resolve().parents[1] / "Bridges/DefaultUIPlusPlus/Layout.lua"


def reviewed():
    match = re.search(r'local transfer = \{[^\n]*version = "(\d+\.\d+\.\d+)"', ADAPTER.read_text(encoding="utf8"))
    if not match:
        raise ValueError("Missing reviewed DPP version in Offhand")
    return match[1]


def published(html):
    tags = re.findall(r'<[^<>]*\bdata-project="1823748"[^<>]*>', html)
    versions = {v for tag in tags for v in re.findall(r'\bdata-latest="v?(\d+\.\d+\.\d+)"', tag)}
    if len(versions) != 1:
        raise ValueError("Missing or ambiguous DefaultUI++ release metadata")
    return versions.pop()


def check():
    expected = reviewed()
    with urlopen(SITE, timeout=12) as response:
        current = published(response.read(1024 * 1024).decode("utf8"))
    if current != expected:
        raise ValueError(f"DefaultUI++ {current} differs from reviewed {expected}. "
                         "Review stock layout and profile changes per docs/DPP-UPDATES.md.")
    print(f"DefaultUI++ {current} matches the adapter version. Metadata only.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--warn-only", action="store_true")
    args = parser.parse_args()
    try:
        check()
    except (OSError, ValueError) as error:
        if not args.warn_only:
            raise SystemExit(str(error))
        print(f"::warning::DPP release check needs review. {error}")
