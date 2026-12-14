# Shared addon engineering reference

<!-- wowkb:reference:start -->
For all World of Warcraft addon development, research and supporting Companion work, use `D:/Tools/Code/N4UXADDONS/wow-addon-knowledge` as the first-line shared knowledge project. Read its `README.md` and `skills/wow-addon-research/SKILL.md`. Run `scripts/wowkb.ps1` from that knowledge root (or invoke it by absolute path) for `status` and the appropriate `ask`, `api`, `search` or `study` query before making API or engineering decisions. Supply the exact client/build where relevant; record the local evidence used or the unresolved gap.

Live addon source and observed target-client behavior remain authoritative. Keep declarations, source studies, simulations and live evidence distinct. If local knowledge is missing or stale, verify the appropriate upstream and record a source-backed finding or gap in the shared project. Do not infer absence or combat/taint safety from retrieval results. Keep reference caches out of addon packages.

Apply this rule to existing and future addon projects, including checkouts outside the current workspace. At new-project setup, add a root `AGENTS.md` with this canonical reference so the convention travels with the repository. If the knowledge path is unavailable, report the access gap and use verified project/upstream evidence explicitly; do not silently claim the knowledge project was consulted.
<!-- wowkb:reference:end -->

## Compatibility regression checks

All new or changed addon integrations follow [Addon resilience](docs/ADDON-RESILIENCE.md).
Use registry dispatch, owned fitters, guarded provider operations and verified
placement. Keep vendor semantics and ownership decisions in the adapter.
Add a Lua regression with a literal bridge path. For intentional inventory
changes, review the [bridge audit](docs/BRIDGE-AUDIT.md) and regenerate it
with `python scripts/audit-addon-bridges.py --write`. Run
`python scripts/audit-addon-bridges.py --check` and
`python -m unittest discover -s tests -p test_bridge_audit.py`.
Review any direct writes individually with a rationale and regression coverage.
Keep manually learned, fixed and scanner rules on the shared guarded paths.

For addon UI, frame ownership, persistence, input or compatibility changes, run
`python scripts/check-compatibility.py` and the checker tests in
`tests/test_compatibility_check.py`. Preserve existing regression suites.
Use `docs/COMPATIBILITY.md` for supported scenarios and remaining live checks.

Before live QA, compare the installed addon with the intended checkout using
`--installed <Offhand-folder>`. Record deliberate differences from other
candidate branches rather than overwriting them. Before release, test the
combined candidate using the [Forever release pass](docs/COMPATIBILITY.md#forever-release-pass)
and check `--require-fresh-live --package <tested-addon.zip>` with the actual
Forever `--installed` path. For OpenMap bridge changes, run the
[reviewed provider replays](docs/COMPATIBILITY.md#openmap-update-checks). Historical
receipts outside the active release scopes are reference material. A source fingerprint
mismatch requires a new live run for that scope, not an edited hash alone.
Keep simulations, real interactions, reporter acceptance and release evidence
distinct. Do not call an untested addon version or deferred scenario verified.
