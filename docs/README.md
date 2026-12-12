# Offhand documentation

For installation and player setup, start with the [project README](../README.md). For the addon or Companion files shipped with a particular version, use its tag and downloads on [GitHub Releases](https://github.com/N4UX-GIT/Offhand-DualMonitor/releases).

## Development guides

| Task | Where to start |
| --- | --- |
| Change the addon | The [addon development workflow](ADDON-DEVELOPMENT.md) covers branch roles, client scope and promotion. Check load order in the [default manifest](../Offhand.toc) or the manifest for your client, such as [Forever](../Offhand_Forever.toc). |
| Integrate another addon | The [bridge guide](BRIDGES.md) explains how integrations register with Offhand. Consult the [window catalog](ADDON-WINDOW-CATALOG.md) and [third-party compatibility notes](THIRD-PARTY-COMPATIBILITY.md) for provider-specific behavior. |
| Work on Companion | The [Companion guide](../Companion/README.md) covers setup and operation. See the [Linux and Wine guide](../Companion/Linux.md) for that platform and the [Store guide](../Companion/Store/README.md) for Windows packaging. |
| Edit the website | The [website source](../Website/) contains the public pages and setup guides. From the repository root, run `node tests/website-integrity.mjs` after editing pages or links. |

## Testing and releases

- For Beta 50 and Windows Companion Beta 7, use the [reviewed package staging procedure](BETA50-STAGING.md) and [release audit](BETA50-RELEASE-AUDIT.md).

- For supported scenarios, remaining live checks and release criteria, start with the [compatibility guide](COMPATIBILITY.md). It links checks to their [recorded test evidence](../tests/compatibility/).
- For reported problems and earlier test sessions, use the [issue ledger](ISSUES.md) and [QA notes](../tests/QA-notes.md). Match the client, build and scenario to the change you are reviewing.
- For an addon release, see the [packager](../package.ps1), [archive verifier](../scripts/verify-addon-archive.py) and [release workflow](../.github/workflows/release.yml). The [release notice guide](ADDON-RELEASE-NOTICES.md) covers what players see in game.

## Historical investigations

Routine CI builds and verifies the addon and Windows Companion versions declared in the checkout's `Offhand.toc`. To run the historical publication checks as well, select **Run workflow** on the CI workflow. The historical preparation scripts fetch the Beta 29 addon ZIP from CurseForge file 9545550 and the Beta 30 addon ZIP and Companion 2.1.3 or 2.1.5 files from GitHub Releases as needed. They verify SHA-256 against the tracked receipts and reuse verified files under `dist/published-assets/`. The [Store hotfix record](../Companion/Prepared/2.1.3-store-hotfix-build10/README.md) links to the original executable and its receipt.

Search this directory by feature, client, beta number or date to find the record for a particular build. For example, the [Beta 39 Forever QA report](FOREVER-BETA39-RELEASE-QA.md) records that release's checks, and the [November website capture notes](WEBSITE-LIVE-CAPTURES-20261109.md) document a specific set of screenshots. The [evidence directory](evidence/) holds supporting files cited by these kinds of reports.
