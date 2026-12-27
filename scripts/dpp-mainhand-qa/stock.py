"""Run Offhand's fit tests with reviewed, unmodified DPP sources in isolation."""
import argparse
import hashlib
from pathlib import Path

from patch import EDIT, INPUT, read, replay

# Keep the old QA patch tool restricted to its original release. The newer
# stock solvers share source bytes and differ in the package metadata.
TOCS = {
    "9209051ba26bd4ed982d68ca011aea7e6e7f9a47f83c69e34bf236d6d393920d": "0.8.4",
    "666c87742d679cbb6f2eeb487b4269404153499a0c7cfd2ad5d3befc15c0e560": "0.8.7",
    "5c10387dfd844eec80465f8b78447f5e9bb8a5a54a0dde6fc1ae31c8ec46df69": "0.8.8",
    "81c7acd211d54c17645e267d4db64ac7aa5ff200c3e15e625049875f785df58b": "0.8.5",
}
NEW_INPUT = {
    "Pure/LayoutMath.lua": "8fbad45174f3cfd98afcbc1c1a498c455332eca59686ec6721f6fa1841220014",
    "Pure/MoverMath.lua": "8fb77e0a5db2ee2570b3b310b45c8f6dc8339f143d63aa2de2a35388f8806d67",
}
NEW_LAYOUT = {
    "Layout/Presets/Base.lua": "ec2e513a9298282bfb4605e1246f59143b9061c1e7d578346cea00f549e52104",
    "Layout/Layout.lua": "d84257f58ca8044acb9a35f700f6531e5729a42056c79a33e43f54b157f0cfcd",
    "Layout/Cooldowns.lua": "2a74d73405deb44c9f498cbd9a0ebd5cb91e95812e3e3b61c7157736de272f8b",
}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addon", type=Path, help="DefaultUIPlusPlus folder")
    parser.add_argument("--originals", type=Path, help="Optional stock files from the local QA backup")
    args = parser.parse_args()
    root = args.addon.resolve()
    baseline = (args.originals or root).resolve()
    toc = "DefaultUIPlusPlus.toc"
    digest = hashlib.sha256(read(root, toc)).hexdigest()
    inputs, layout = INPUT.copy(), EDIT.copy()
    if digest in TOCS:
        if args.originals:
            parser.error("--originals is limited to the 0.8.2 trial")
        inputs.update(NEW_INPUT)
        inputs[toc] = digest
        layout.update(NEW_LAYOUT)
    original = {name: read(baseline, name, digest) for name, digest in layout.items()}
    replay(root, original, stock=TOCS.get(digest, "0.8.2"), hashes=inputs)


if __name__ == "__main__":
    main()
