# In-game release notes

The addon checks for an unseen release on its first world entry after login.
Dismissal records the full addon version in account SavedVariables, so reloads
and character swaps do not repeat the notice. Downgrades preserve a newer
acknowledgement. A saved setup handoff takes priority on that login; the notice
remains unread. The player can always reopen it with `/offhand whatsnew`.

Beta 56 opens with the Mainhand setup guide. Forever also describes the
optional first-map shortcut. All clients show window recovery and the
copyable diagnostics report. Forever adds workspace, chat and HUD fixes.
Retail instead describes the position of the character sheet next to the
Warband transfer preview on one screen. Windows Companion Beta 11 closes
the guide. This gives four pages on Forever and Retail and three elsewhere.
An older recorded Windows span adds the existing version reminder first.
The paired version does not imply a Microsoft Store rollout.

The previous private Beta 56 ZIP used a generic link. Anyone who dismissed
that notice can replay the updated pages with `/offhand whatsnew`. The
account-wide acknowledgement still uses the full version.

Beta 55 on Forever keeps Beta 54's Mainhand, scale, addon and window topics
in order. The scale page explains the corrected upgrade behavior and preview.
A fifth page covers the new display and addon placement fixes. An eligible
keyboard and mouse profile gets a
separate scale decision before the guide when spanned. If the user sees
the guide on one screen, the pending decision can still appear on a later
span. Dismissing the guide does not acknowledge any profile's scale.
Choosing **Later** postpones the decision until the next UI session.
The recovery dialog uses the same theme border as the guide. Both are
translated in all 11 locales. The paired Companion and Store hint are unchanged.

Beta 54 opened on Forever with Mainhand placement and the two restore
actions, followed by the change from 70% to WoW scale, HUD addon fixes
and pop-up and window fixes. Other clients get a single Forever summary.
An older recorded Windows span adds one reminder before these pages.
Windows Companion remains at 2.1.9 Beta 9. The guide and DaylightUI
setup step have translations in all 11 locales. A player who dismissed
an earlier Beta 54 build can replay it with `/offhand whatsnew`.

The Beta 52 source guide opens with switching linked layouts on Forever
or separate keyboard and mouse layouts on Retail. Both explain automatic
pairing during setup, copying an existing layout and the free character
slot needed on first use. Forever also covers fitting DefaultUI++ to a
shorter screen and fixes for restoring the window and logging out.
Windows Companion Beta 9 closes the guide and is the only page on other
clients. That gives six pages on Forever and four on Retail. The first-run
guide still takes priority. The staged RC2 archives predate these revisions.

### Companion reminder

Starting with Beta 52, an older recorded Windows span adds a separate
**Check your version** page before the usual guide. Only this page highlights
**Companion updates**. It shows the recorded version and the recommendation,
bringing the total to seven pages on Forever, five on Retail and two elsewhere.
The recommendation comes from the paired Companion
metadata in the addon manifests. The minimum supported version and its
compatibility warning are independent. Dismissal follows the usual release
rules. Updating Companion alone never triggers a new dialog.

At login, `UI/WhatsNew.lua` remembers the version from
`OffhandCompanionTopology.companionVersion` in `OffhandDB.lastWindowsSpanVersion`,
even during first setup or after dismissal. The Windows writer in
`Companion/Source/Program.cs` can refresh the recorded layout. The addon
cannot tell which executable is installed now. It uses the saved version
only when the generated file is absent or reset to the packaged
`Core/CompanionTopology.lua` stub. If an upgrade erased the file before the
first recording, there is no suggestion until a version is known.
An unreadable version or another platform clears the Windows record.
`Companion/Linux/offhand_companion/topology.py` identifies Linux explicitly
and writes a separate platform version alongside a compatibility version.

The revised Beta 51 guide has seven pages on Forever. The first explains
how to save and import Offhand Layouts and when a free character slot is
needed. The second covers linking HUDs and panel presets to display modes
and confirming a switch. The remaining pages cover DefaultUI++ and ElvUI
previews, DaylightUI profiles, addon window conflicts, workspace and OpenMap
fixes, and backpack recovery.
Other clients see only the addon window page. The Companion stays on Beta 7.
The December 15 archive contains the earlier two-page Forever guide.
Readers who already dismissed Beta 51 can replay the revised guide with
`/offhand whatsnew` once they install a build containing it.

Beta 50 has five pages covering setup and performance, Forever addons,
Gamepad UI, incoming heals and Wrath placement, and Windows Companion
Beta 7. The source contains matching titles and bodies in all 11 locales.
Use `lua tests/whats-new.lua` to check the page order, replay and fit.

Beta 47 has four shared pages for addon discovery, alert placement, Forever
fixes and Windows Companion guidance. CoA players see an additional page first
for cursor and DragonUI fixes.

Before packaging an addon release:

Lead with the change most players can use. Group features and improvements
by task, then cover key bug fixes under their own heading. Describe an
existing feature in terms of what now works better. For a fixes-only release,
use **Bug fixes** and name the symptoms players will recognize. Keep the full
change history in the changelog. Present the dialog text for review before
final packaging.

Use the release version as the dialog title and **Category · Topic** as each
localized page heading. Use **Features & improvements** for player actions,
**Bug fixes** for corrected symptoms, and the platform name for Companion
changes (for example, **Windows Companion · Span guidance**). Name the client
when the advice is specific to it. Give the benefit first, followed by where
to find the control. Credit contributors on the page about their work.

Keep Previous, page count and Next (Done on the last page) in the same
positions. Use the standard small button font for navigation and both footer
actions. Indicate a suggested action with the theme styling. Give longer
translations space to wrap.

Write menu paths with words or an ASCII greater-than sign, as in
`Key Bindings > Offhand`. Use words for directions. WoW fonts can leave a
blank where a Unicode arrow appears. Apply this convention in every locale.

1. Add the exact manifest version, including its beta suffix, to the release
   table in [UI/WhatsNew.lua](../UI/WhatsNew.lua). For a release with several
   distinct features, give the entry an ordered `pages` list and a locale key
   `prefix`. Supply a `_TITLE` and `_BODY` for each topic in every locale.
   Tell players where the control lives, what changes when they use it, and
   which client or addon the advice applies to. A short notice can use a
   single `highlights` entry. Link to the full notes on the matching release.
2. For a paired release with several pages, put the Companion version,
   changes and download options in the guide. Keep the conditional first-page
   reminder separate from the general Companion feature description. For a paired
   single-page notice, use `companion` and a localized `companionNote`.
3. Update `storeVersion` only after verifying public Microsoft Store
   availability. A paired release, portable ZIP, Store submission, or private
   flight is not evidence of public availability. If the Store is behind, keep
   its last confirmed version. For Beta 32 the public US and DE catalog records
   for product `9PL4PW84Q90W` listed the `2.1.700.0` package (Companion 2.1.7).
4. Run `lua tests/whats-new.lua` and the manifest and locale checks. On a test
   installation, check a login with an older or missing Companion handoff,
   dismiss and reload, then open the notice again with the slash command. Check
   the copy field and placement on a narrow Mainhand, including Forever's
   Gamepad UI, and check an upgrade with an up-to-date handoff. For a paged
   guide, check Previous, Next, Done, scrolling and dismissal mid-guide. The
   slash command should reopen the guide on its first page.

Guides before Beta 52 use the confirmed Store version for their Store hint.
The current recommendation makes no claim about Store availability.
**Companion updates** opens a platform chooser with copyable addresses for the
Windows Microsoft Store listing and the public Linux GitHub releases. Verify
each destination while signed out before adding a platform. Back returns to
the current page. **Release notes** provides the matching release URL.
