"""Run Offhand's fit tests with reviewed, unmodified DPP sources in isolation."""
import argparse
from pathlib import Path

from patch import EDIT, read, replay


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addon", type=Path, help="DefaultUIPlusPlus folder")
    parser.add_argument("--originals", type=Path, help="Optional stock files from the local QA backup")
    args = parser.parse_args()
    root = args.addon.resolve()
    baseline = (args.originals or root).resolve()
    original = {name: read(baseline, name, digest) for name, digest in EDIT.items()}
    replay(root, original, stock=True)


if __name__ == "__main__":
    main()
