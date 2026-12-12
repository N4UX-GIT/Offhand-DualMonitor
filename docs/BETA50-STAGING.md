# Offhand Beta 50 and Windows Companion Beta 7

## GitHub publication on December 12, 2026

[Offhand Beta 50](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.5-beta.50)
and [Windows Companion Beta 7](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/v2.1.9-beta.7)
were published as prereleases at `b7a0377b`. All seven public assets matched
the staged bytes. The [285-file candidate](BETA50-RELEASE-AUDIT.md#full-merge-for-review)
was built at `3d9a01e3` and passed both Forever checks.

The [addon](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/runs/48971529317)
and [Companion](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/runs/48971526784)
source reviews passed. GitHub returned HTTP 403 to the read-only runner
when it requested the unpublished drafts. The same verifier with authenticated
local read access passed on drafts 479435673 and 479435675 before publication.

Use the integration revision `84ed3e7a` for historical source checks.
Later README and security guide download links differ from the packaged copies.
The steps below document the original staging process.

## Preparation

1. Review the [addon notes](../RELEASE_NOTES.md), [Companion notes](COMPANION-BETA7-NOTES.md),
   [CurseForge copy](CURSEFORGE-BETA50-NOTES.md) and [Store listing and certification notes](../Companion/Store/STORE-SUBMISSION-2.1.9-BETA7.md).
2. Run the [Forever pass](COMPATIBILITY.md#forever-release-pass) on the
   reviewed ZIP. Archive the preceding records and record the new outcomes.
   Preserve the pre-test and post-test installation comparison and check
   the new integrations in the loaded package.
3. After both live checks pass, pin `SOURCE` in the staging script to the
   commit containing those observations and the identical packaged files.
   Both tags must refer to that reviewed commit. Keep it in the integration
   history. The manual review workflow runs from main.
4. Verify the installed folder and ZIP, then run both preflights and stage
   to a fresh directory. Hold remote changes until the owner approves.
   A merge to main may deploy the public site.

## Local staging

The recorded build is under `dist/beta50-full-3d9a01e3/dist`. Use its four
files and original `checksums-sha256.txt`. The [staging script](../scripts/prepare_beta50.py)
validates both live records, ZIP contents, embedded executable and hashes.
It creates no tags or GitHub objects.

```powershell
python scripts/prepare_beta50.py stage dist/beta50-full-3d9a01e3/dist dist/beta50-approved
```

| Proposed tag | Files in the matching output subfolder |
| --- | --- |
| `v2.1.9-beta.7` | `Offhand-Companion-v2.1.9-beta.7.zip`, `Offhand.exe`, `checksums-companion-v2.1.9-beta.7-sha256.txt` |
| `v2.1.5-beta.50` | `Offhand-v2.1.5-beta.50.zip`, `Offhand-Complete-v2.1.5-beta.50.zip`, `checksums-sha256.txt`, `addon-verification-v2.1.5-beta.50.json` |

Each adjacent `<tag>.md` is the GitHub release body. Keep the hidden Companion version marker. The unsigned Store MSIX stays outside both folders.

## Manual checks and later release

1. Run the [Forever release check](COMPATIBILITY.md#forever-release-pass) against the staged addon ZIP and installed Forever folder. Compare the four distribution hashes in the [package audit](BETA50-RELEASE-AUDIT.md#full-merge-for-review).
2. Once integrated, run **Review Beta 50 and Companion Beta 7** from `main` for each tag. Leave the draft ID empty for preflight. The workflow is manual and has read-only access. The [legacy workflow](../.github/workflows/release.yml) excludes both tags.
3. Only after authorization, verify that neither target is taken, tag the reviewed commit and prepare two unpublished prerelease drafts. Attach only the files for the corresponding tag and copy its Markdown body. Preserve existing releases. Confirm the tags resolve to the reviewed commit before uploading.
4. Supply each numeric draft ID to the same manual workflow. It checks the tag, draft and prerelease flags, notes, file list, checksums and payloads. If the runner cannot read private drafts, use a checkout with fetched tags and authorized GitHub CLI read access to run `python scripts/prepare_beta50.py verify-draft <tag> <draft-id>`. A failed lookup leaves the review pending.
5. Hold publication for explicit approval. Release Companion first so the separate download linked from the addon is available. Verify downloads against the reviewed hashes before updating public website links. Store submission and CurseForge distribution are separate operations.

If validation fails, leave the drafts unpublished and keep the current downloads. The two local preflight commands are `python scripts/prepare_beta50.py preflight v2.1.9-beta.7` and `python scripts/prepare_beta50.py preflight v2.1.5-beta.50`.
