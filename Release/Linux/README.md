# Linux Companion release review

Abysmal Kabal leads Linux development and desktop testing. N4UX reviews the
tested packages here for distribution. The [0.9.0 tester release](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases/tag/linux-companion-v0.9.0)
is the migration baseline. Its five published hashes are in
[v0.9.0/SHA256SUMS.txt](v0.9.0/SHA256SUMS.txt). The version is independent
of the Windows Companion and addon versions.

## Current packages

[Companion/Linux/Build](../../Companion/Linux/Build/) holds the exact five
approved packages and `SHA256SUMS.txt`. Linux lead [Abysmal Kabal](https://github.com/Abysmal-Kabal)
can push tested candidates directly to [linux/develop](https://github.com/N4UX-GIT/Offhand-DualMonitor/tree/linux/develop).
Keep experimental builds in the Linux development repo.

Before each handoff, merge the latest `main` into `linux/develop` without
force-pushing. Push the Linux changes and open a pull request from
`linux/develop` to `main`. Include the tested environments, package hashes
and any remaining QA gaps. N4UX reviews and merges the candidate once the
Windows, Linux and CodeQL checks pass. N4UX creates the release tag.

## Approve and publish downloads

1. Complete the review below. In the approval PR, include the reviewed
   `Release/Linux/v<version>/SHA256SUMS.txt`, copy the six verified files into
   `Companion/Linux/Build/`, and put the version alone in
   [approved.txt](approved.txt). N4UX merges this change to `main`.
2. Publish the six matching assets under `linux-companion-v<version>` in
   this repository. Keep the repository-wide Latest slot unchanged.
   Only an explicitly approved version is eligible, including a prerelease.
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
2. Download the combined review artifact from that successful run. Compare
   the SHA-256 of its `SHA256SUMS.txt` with the independent job summary.
   Review the five hashes in a PR under `Release/Linux/v<version>/`. Give a
   changed build a new version. Keep previous manifests for rollback.
3. Extract the bundle outside the checkout. Run
   `python scripts/stage-linux-companion.py <version> --source <directory>`
   using the reviewed manifest. Retain those exact packages and checksums
   beyond the Actions retention period. Keep them separate from the addon
   ZIP and Windows portable build.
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
