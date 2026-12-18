# Offhand 2.1.5 Beta 52

The reviewed source is `b849cb14e98360ffa172c59db5ac4362b9fee4b5`.
The [Forever checks](BETA52-LAYOUTS.md#beta-52-rc4-on-18-december-2026)
used the addon ZIP below and the published portable Windows Companion
2.1.9 Beta 9. Complete contains the same 296 addon files. Its executable,
license and portable readme match the published Companion archive.

| Archive | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.52.zip | `eff790df6c45c648f54cd85924e30a824ad21af25b08edd293049c39a559d913` |
| Offhand-Complete-v2.1.5-beta.52.zip | `970c45755537d834e741597419cbc59865900b2f80f0dabe681d19b26af2c17b` |

The full-slot test passed after a UI reload on layouts52-07. A Lua test
covers setup and retry with five occupied character slots. In the
[RC2 restart checks](BETA52-LAYOUTS.md#full-restart-control-on-18-december-2026)
the fifth layout disappeared even with the Offhand addon disabled.
First setup after a full restart with five persistent character layouts
remains unverified.

## Local checks

Run the [Forever release pass](COMPATIBILITY.md#forever-release-pass)
again if the package or relevant sources change. The clean Windows CI
build writes new archives. Run that test in another checkout to preserve
the tested ZIPs. To stage the originals into a fresh directory, run

```sh
python scripts/prepare_beta52.py preflight v2.1.5-beta.52
python scripts/prepare_beta52.py stage dist dist/beta52-staged
```

## After publication approval

1. Preserve the reviewed commit when merging to main. Check CI and run
   [Review Beta 52](../.github/workflows/beta52-review.yml) on main with
   the draft ID blank. The legacy release workflow skips this tag.
2. Tag the reviewed commit as `v2.1.5-beta.52`. Create a draft GitHub
   prerelease using `dist/beta52-staged/v2.1.5-beta.52.md` and the four
   files in `dist/beta52-staged/v2.1.5-beta.52/`. Companion keeps its
   existing release.
3. Run Review Beta 52 with the numeric draft ID. If the read-only runner
   cannot access the draft, fetch the tag and run the same check locally
   from an authenticated checkout.

   ```sh
   python scripts/prepare_beta52.py verify-draft v2.1.5-beta.52 <draft_id>
   ```

4. Publish the verified GitHub prerelease. Upload only the addon ZIP as a
   CurseForge beta with the [CurseForge notes](CURSEFORGE-BETA52-NOTES.md).
   Compare the public downloads with the reviewed hashes above.
