# Companion 2.1.3 Store hotfix, build 2.1.3.10

The settings-persistence hotfix was packaged for Store version **2.1.301.0**.
The [original executable](https://github.com/N4UX-GIT/Offhand-DualMonitor/blob/de8ec4946483070350a25f1c4e7090e52e52d7c2/Companion/Prepared/2.1.3-store-hotfix-build10/Offhand.exe) is available in Git history.
The [submission receipt](release.json) records SHA-256 hashes for the executable and MSIX.

Runtime source is commit a9a5d15e20a5506ab51382eb86c92fda26ad6c90.
An isolated MSIX registration/upgrade used byte-identical baseline and hotfix
executables with a distinct unsigned test identity. Legacy import, repeated
saves, relaunch, Unicode/unknown fields, lock failures and retry passed. The
real Store installation and its preferences were unchanged, and the test
package was removed. This does not establish affected-machine reproduction or
an upgrade under the production package identity.

WACK overall PASS, all 13 required tests passed. One optional blocked-executable
finding was reviewed and retained: existing user-initiated URI Process.Start
calls and CsI bytes within the unchanged icon PNG. Local Defender scans of the
EXE, candidate ZIP and submission MSIX found no threats. No Microsoft AV review
determination is implied.

Original 2.1.3 and Beta20 archives remain frozen. The source add-on keeps its
Beta27 version and protocol. See the dated incident record for evidence and
the [Store submission status](../../../docs/COMPANION-STORE-HOTFIX-SUBMISSION-20261108.md).
