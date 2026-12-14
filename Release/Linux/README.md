# Linux Companion release review

Abysmal Kabal leads Linux development and desktop testing. N4UX reviews the
tested packages here for distribution. The [0.9.0 tester release](https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases/tag/v0.9.0)
is the migration baseline. Its five published hashes are in
[v0.9.0/SHA256SUMS.txt](v0.9.0/SHA256SUMS.txt). The version is independent
of the Windows Companion and addon versions.

## Rehearse the handoff

Run from the Offhand repository root with Python 3.10 or newer.

```sh
python -m unittest discover -s tests -p test_linux_handoff.py
python scripts/stage-linux-companion.py 0.9.0 --legacy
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
4. For a future approved Linux release use `linux-companion-v<version>` in
   Offhand-DualMonitor. The existing addon release workflow listens for
   `v*` tags. Keep the Linux release out of the repository-wide Latest slot.
   A prerelease is for manual testing until updater eligibility is verified.

## Switching downloads

Keep [current downloads](https://github.com/Abysmal-Kabal/offhand-linux-companion-releases/releases)
available during migration. Before switching, test an updater that selects
only Linux-prefixed tags with all five expected packages and checksums in
the shared repository. Include newer addon and Windows tags in the test.
Provide a final transition build through the old channel or explicit manual
upgrade instructions for installed clients. Test both fresh installs and
upgrades before changing addon links, website instructions or package URLs.
Keep the old feed and the last verified packages available for rollback.
