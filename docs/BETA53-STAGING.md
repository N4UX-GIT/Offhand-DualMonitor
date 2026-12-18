# Offhand 2.1.5 Beta 53

The reviewed source is `85896f15e8e628591520109a3747445aa7f456ac`.
The [Forever release checks](BETA53-LIVE.md) used the addon ZIP below with
portable Windows Companion 2.1.9 Beta 9. Complete contains the same addon
and the published Companion. Both ZIPs are staged locally.

| Archive | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.53.zip | `f8a0e69d2ea2d60555361a881b09c1b288f77cd7f95fee432ddc01defb37c485` |
| Offhand-Complete-v2.1.5-beta.53.zip | `bbf674b3d532d1a8aa3eedace6301bbe01e6348bd489c24e1e828a2849d34403` |

The secondary workspace regression uses a simulated layout. The live
restart covered two physical displays. [All nine DefaultUI++ presets](DPP-PRESET-LIVE.md)
were exercised on the placement build before packaging. Combat, controller
and the [five-slot cold start](BETA52-STAGING.md) remain unverified.

## Local checks

Run the [Forever release pass](COMPATIBILITY.md#forever-release-pass)
again if the package or relevant sources change. The clean Windows CI
build writes new archives. Run that test in another checkout to preserve
the tested ZIPs. To stage the originals into a fresh directory, run

```sh
python scripts/prepare_beta53.py preflight v2.1.5-beta.53
python scripts/prepare_beta53.py stage dist dist/beta53-staged
```

## After publication approval

1. Preserve the reviewed commit when merging to main. Check CI and run
   [Review Beta 53](../.github/workflows/beta53-review.yml) on main with
   the draft ID blank. The legacy release workflow skips this tag.
2. Tag the reviewed commit as `v2.1.5-beta.53`. Create a draft GitHub
   prerelease using `dist/beta53-staged/v2.1.5-beta.53.md` and the four
   files in `dist/beta53-staged/v2.1.5-beta.53/`. Companion keeps its
   existing release.
3. Run Review Beta 53 with the numeric draft ID. If the read-only runner
   cannot access the draft, fetch the tag and run the same check locally
   from an authenticated checkout.

   ```sh
   python scripts/prepare_beta53.py verify-draft v2.1.5-beta.53 <draft_id>
   ```

4. Publish the verified GitHub prerelease. Upload only the addon ZIP as a
   CurseForge beta with the [CurseForge notes](CURSEFORGE-BETA53-NOTES.md).
   Compare the public downloads with the reviewed hashes above.
