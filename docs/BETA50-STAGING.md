# Offhand Beta 50 and Windows Companion Beta 7

**Hold staging until the replacement ZIP passes the full workspace restart.**
The [provider retests](FOREVER-INDIVIDUAL-BRIDGES-20261212.md) and
[backpack checks](COMPATIBILITY.md#december-12-replacement-beta-50) passed.
The source and command below refer to the superseded pair. Do not tag
that revision or distribute those files.

## Reviewed source

Both proposed tags point to `5d0c0c60d2f8035c7bce194f295eb8e043a2fc88`.
This commit contains the [tested runtime](BETA50-RELEASE-AUDIT.md), the live receipts and the final bundle notes. It precedes local merge `53c61b53`. Preserve this commit in the history when integrating the release branch. A squash that leaves it unreachable will prevent checkout of the reviewed source.

The merged README adds a contributor map and produces a different archive. Use the original reviewed files. If choosing a new source or changing package bytes, repeat the applicable live checks and review the new hashes before updating this workflow. The release checks reject changes to the runtime, packager or Companion source and recognize the specific README from the merge.

## Local staging

Use the four reviewed files and their original `checksums-sha256.txt`. The [staging script](../scripts/prepare_beta50.py) takes an input folder and a fresh output path. It checks the tagged source if present, exact hashes, ZIP contents and embedded executable. It creates no tags or GitHub objects.

```powershell
python scripts/prepare_beta50.py stage dist/beta50-beta7-858ed5fb dist/beta50-companion7-release
```

| Proposed tag | Files in the matching output subfolder |
| --- | --- |
| `v2.1.9-beta.7` | `Offhand-Companion-v2.1.9-beta.7.zip`, `Offhand.exe`, `checksums-companion-v2.1.9-beta.7-sha256.txt` |
| `v2.1.5-beta.50` | `Offhand-v2.1.5-beta.50.zip`, `Offhand-Complete-v2.1.5-beta.50.zip`, `checksums-sha256.txt`, `addon-verification-v2.1.5-beta.50.json` |

Each adjacent `<tag>.md` is the GitHub release body. Keep the hidden Companion version marker. The unsigned Store MSIX stays outside both folders.

## Manual checks and later release

1. Run the [Forever release check](COMPATIBILITY.md#forever-release-pass) against the staged addon ZIP and installed Forever folder. Compare the [five hashes](BETA50-RELEASE-AUDIT.md#local-package-checksums-for-9e17c9b5).
2. Once integrated, run **Review Beta 50 and Companion Beta 7** from `main` for each tag. Leave the draft ID empty for preflight. The workflow is manual and has read-only access. The [legacy workflow](../.github/workflows/release.yml) excludes both tags.
3. Only after authorization, verify that neither target is taken, tag the reviewed commit and prepare two unpublished prerelease drafts. Attach only the files for the corresponding tag and copy its Markdown body. Preserve existing releases. Confirm the tags resolve to the reviewed commit before uploading.
4. Supply each numeric draft ID to the same manual workflow. It checks the tag, draft and prerelease flags, notes, file list, checksums and payloads. If the runner cannot read private drafts, use a checkout with fetched tags and authorized GitHub CLI read access to run `python scripts/prepare_beta50.py verify-draft <tag> <draft-id>`. A failed lookup leaves the review pending.
5. Hold publication for explicit approval. Release Companion first so the separate download linked from the addon is available. Verify downloads against the reviewed hashes before updating public website links. Store submission and CurseForge distribution are separate operations.

If validation fails, leave the drafts unpublished and keep the current downloads. The two local preflight commands are `python scripts/prepare_beta50.py preflight v2.1.9-beta.7` and `python scripts/prepare_beta50.py preflight v2.1.5-beta.50`.
