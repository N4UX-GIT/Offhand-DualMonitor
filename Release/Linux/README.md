# Linux Companion release review

Abysmal Kabal leads Linux development and desktop testing. N4UX reviews the
tested packages here for distribution. The [0.9.0 tester release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/linux-companion-v0.9.0)
is the migration baseline. Its five published hashes are in
[v0.9.0/SHA256SUMS.txt](v0.9.0/SHA256SUMS.txt). The version is independent
of the Windows Companion and addon versions.

## For the Linux lead

1. Push tested source changes under `Companion/Linux/` to
   [linux/develop](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/linux/develop).
   Use the current branch, including the latest main changes. Leave `Build/`
   and `Release/Linux/` to the automation.
2. Wait for [Prepare Linux candidate](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/workflows/linux-candidate.yml)
   to add the review commit, then [open the PR into main](https://github.com/N4UX-GIT/Offhand-DualMonitor/compare/main...linux/develop?expand=1).
   Include a short changelog, tested environments and remaining QA gaps.

An unchanged source version advances one patch, for example `0.9.0` to
`0.9.1`. To choose a different higher version, set `__version__` in
`Companion/Linux/offhand_companion/__init__.py` to `major.minor.patch`.
The workflow keeps the same version for revisions of an unmerged candidate.
Released manifests cannot be replaced. Use GitHub's prerelease flag for
tester builds.

The workflow runs the Linux tests and builds Debian, Fedora, openSUSE,
Arch and per-user packages. It checks the Wine helper and package metadata,
then commits the five files, `SHA256SUMS.txt`, the versioned checksum copy,
a source fingerprint, the proposed `approved.txt` and version metadata.
A run can only update its original source revision. An incomplete build
leaves the branch unchanged. If a build fails, fix and push the source or
run the workflow again on `linux/develop`.

Before further changes, pull the bot commit into your branch. New source
pushes refresh the same PR. If the PR is already open, GitHub may ask a
writer to approve the checks on the bot commit. The required Linux check
rejects a package set that predates the source under review.

## For N4UX

1. Review the candidate below and merge only after QA and required checks.
   The proposed version takes effect only when merged into `main`.
2. Publish the six files in [Companion/Linux/Build](../../Companion/Linux/Build/)
   under `linux-companion-v<version>` in this repository. Keep the
   repository-wide Latest slot unchanged. Only an explicitly approved
   version is eligible, including a prerelease.
3. [Sync Linux downloads](https://github.com/N4UX-GIT/Offhand-DualMonitor/actions/workflows/linux-downloads.yml)
   runs on publication and approval changes. It reads the latest `main`,
   checks the exact published asset names, upload state, URLs and GitHub
   SHA-256 digests against the reviewed files, then advances
   [linux-downloads](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/linux-downloads)
   in one fast-forward update. All six files come from the reviewed Git tree.
   The branch also lists the version and original release. Its rules require
   the GitHub Actions check `Verified Linux release assets` and block force pushes
   and deletion. Preserve the branch and its history.

The [Install table](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/main/Companion/Linux#install)
and install commands always use the same download addresses. CDN caches
can briefly serve an earlier file. If verification fails, retry both downloads
in a fresh directory. Never install a package that fails verification.

Run `python scripts/sync-linux-downloads.py` with GitHub CLI authenticated to
check the public release without publishing. A missing or mismatched asset
leaves the last successful snapshot in place. Correct the release, then run
the workflow on `main` to retry. A daily check catches missed events. If another
workflow publishes with `GITHUB_TOKEN`, dispatch this workflow explicitly for
immediate promotion. To roll back, review a PR restoring the previous version
and Build files while retaining the earlier release and manifest.

## Rehearse the handoff

Run from the Offhand repository root with Python 3.10 or newer.

```sh
python -m unittest discover -s tests -p test_linux_handoff.py
python scripts/stage-linux-companion.py 0.9.0 --published
```

The second command downloads the versioned tester assets, checks their
manifest against the reviewed copy and verifies the bytes of every package.
It creates `dist/linux-companion-v0.9.0/` only after all five checks pass.
It leaves existing output untouched. No package is executed or published.

## Review a new candidate

1. Record the Linux version, exact build commit and run, paired addon and
   Companion versions and live QA results. Check span, restore, restart and
   updating from the last public version. Confirm both X11 and XWayland with
   testers. Keep private run links in the development repository.
2. Compare the source revision and hashes in the successful workflow run
   with the PR. Review the five hashes in `Release/Linux/v<version>/` and
   the proposed version in [approved.txt](approved.txt). Check the candidate
   directly from a checkout of the PR head using
   `python scripts/stage-linux-companion.py <version> --source Companion/Linux/Build`.
3. Test those exact files and keep any failed or superseded build out of
   public releases. Preserve all previously published manifests. Keep the
   Linux files separate from the addon ZIP and Windows portable build.
4. For an approved Linux release use `linux-companion-v<version>` in
   Offhand-DualMonitor. The existing addon release workflow listens for
   `v*` tags. Keep the Linux release out of the repository-wide Latest slot.
   A prerelease is for manual testing until updater eligibility is verified.

## Upgrades from 0.9.0

The 0.9.0 prerelease carries the original tester packages. Their updater
uses the old feed. Keep that feed available. Announce the first upgrade
through the [Linux guide](../../Companion/Linux.md) and provide a manual
install path for existing users. New builds use the shared repository and
accept only Linux tags with complete packages and checksums. Keep the
previous release available for rollback.
