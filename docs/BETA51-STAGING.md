# Offhand Beta 51 release preparation

## Local review on December 15, 2026

The addon and Complete archives were built from `be805bde`. The reviewed
revision `28c60076c68f3daad574208243da0268910be013` adds the [Forever test
records](BETA51-QA.md) with the same 296 addon files. The staged copies
passed a local simulation of the GitHub draft check. No remote draft or
release was created during staging.

| Archive | SHA-256 |
| --- | --- |
| Offhand-v2.1.5-beta.51.zip | `e9cdc786d0014bb38c96e04ea8e5a06b99bc28fa4ee25555a4980f426b1b0c63` |
| Offhand-Complete-v2.1.5-beta.51.zip | `384cec545409e44130e07b9f6da22b6a2a33cd245e96f4804e6f77c4705810a3` |

Complete contains the published Windows Companion 2.1.9 Beta 7. The
executable matched its published hash. The [display switching test](BETA51-QA.md#december-15--published-windows-companion-beta-7-display-switching)
passed with that executable. The earlier backpack and restart checks used a
different local build of Beta 7. DPP's own main bar can remain outside the
single-screen window. The game selected layout 5 at login. Applying the linked
layout restored layout 9 through reload. The cause of the native selection
remains open. Tell users to check the active layout before editing.
The [QA log](BETA51-QA.md) records the bag position change and remaining
coverage gaps, including combat and the original timeout report.

## Review and publication after approval

1. Preserve the reviewed revision in the history when merging to main.
   Review CI and run [Review Beta 51](../.github/workflows/beta51-review.yml)
   on main with the draft ID blank. The legacy release job skips this tag.
2. Tag the reviewed revision as `v2.1.5-beta.51`. Use the body from
   `dist/beta51-staged/v2.1.5-beta.51.md` for an unpublished GitHub
   prerelease. Attach the two ZIPs, `checksums-sha256.txt` and
   `addon-verification-v2.1.5-beta.51.json` from
   `dist/beta51-staged/v2.1.5-beta.51/`. Companion stays on Beta 7.
3. Verify the unpublished draft using its numeric ID in Review Beta 51.
   If the read-only runner cannot read drafts, use an authenticated local
   checkout with the tag fetched, as in [Beta 50](BETA50-STAGING.md).

   ```sh
   python scripts/prepare_beta51.py verify-draft v2.1.5-beta.51 <draft_id>
   ```

4. Publish the verified GitHub prerelease and upload the addon ZIP to
   CurseForge as a beta with the [CurseForge notes](CURSEFORGE-BETA51-NOTES.md).
   Check public downloads against the staged hashes.
