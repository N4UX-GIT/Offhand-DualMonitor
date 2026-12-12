# Offhand Beta 50 and Windows Companion Beta 7

**Local preparation only.** The [provider retests](FOREVER-INDIVIDUAL-BRIDGES-20261212.md)
and [both live release checks](COMPATIBILITY.md#december-12-replacement-beta-50)
passed with the replacement ZIP. Keep the earlier `c7a755d8` addon ZIP
and matching Complete bundle out of distribution.

## Reviewed source

Both proposed tags target `7cae5a668932172eee8ec5271d84439656518891`.
It contains the tested `9e17c9b5` runtime, both live records and the
final bundle notes. Preserve this
commit in the integration history so the workflow can check out the
reviewed source. The release script and these instructions must be run
from the follow-up revision that pins this commit.

The reviewed addon includes the merged README. For changed package
bytes, repeat the applicable live checks and review the new hashes.
The release script checks the runtime, packaged documentation, packager
and Companion sources.

## Local staging

Use the four reviewed files and their original `checksums-sha256.txt`. The [staging script](../scripts/prepare_beta50.py) takes an input folder and a fresh output path. It checks the tagged source if present, exact hashes, ZIP contents and embedded executable. It creates no tags or GitHub objects.

```powershell
python scripts/prepare_beta50.py stage dist dist/beta50-companion7-release
```

| Proposed tag | Files in the matching output subfolder |
| --- | --- |
| `v2.1.9-beta.7` | `Offhand-Companion-v2.1.9-beta.7.zip`, `Offhand.exe`, `checksums-companion-v2.1.9-beta.7-sha256.txt` |
| `v2.1.5-beta.50` | `Offhand-v2.1.5-beta.50.zip`, `Offhand-Complete-v2.1.5-beta.50.zip`, `checksums-sha256.txt`, `addon-verification-v2.1.5-beta.50.json` |

Each adjacent `<tag>.md` is the GitHub release body. Keep the hidden Companion version marker. The unsigned Store MSIX stays outside both folders.

## Manual checks and later release

1. Run the [Forever release check](COMPATIBILITY.md#forever-release-pass) against the staged addon ZIP and installed Forever folder. Compare the four distribution hashes in the [package audit](BETA50-RELEASE-AUDIT.md#local-package-checksums-for-9e17c9b5).
2. Once integrated, run **Review Beta 50 and Companion Beta 7** from `main` for each tag. Leave the draft ID empty for preflight. The workflow is manual and has read-only access. The [legacy workflow](../.github/workflows/release.yml) excludes both tags.
3. Only after authorization, verify that neither target is taken, tag the reviewed commit and prepare two unpublished prerelease drafts. Attach only the files for the corresponding tag and copy its Markdown body. Preserve existing releases. Confirm the tags resolve to the reviewed commit before uploading.
4. Supply each numeric draft ID to the same manual workflow. It checks the tag, draft and prerelease flags, notes, file list, checksums and payloads. If the runner cannot read private drafts, use a checkout with fetched tags and authorized GitHub CLI read access to run `python scripts/prepare_beta50.py verify-draft <tag> <draft-id>`. A failed lookup leaves the review pending.
5. Hold publication for explicit approval. Release Companion first so the separate download linked from the addon is available. Verify downloads against the reviewed hashes before updating public website links. Store submission and CurseForge distribution are separate operations.

If validation fails, leave the drafts unpublished and keep the current downloads. The two local preflight commands are `python scripts/prepare_beta50.py preflight v2.1.9-beta.7` and `python scripts/prepare_beta50.py preflight v2.1.5-beta.50`.
