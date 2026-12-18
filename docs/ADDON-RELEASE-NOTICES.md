# In-game release notes

The addon checks for an unseen release on its first world entry after login.
Dismissal records the full addon version in account SavedVariables, so reloads
and character swaps do not repeat the notice. Downgrades preserve a newer
acknowledgement. A saved setup handoff takes priority on that login; the notice
remains unread. The player can always reopen it with `/offhand whatsnew`.

Beta 52 shows automatic first-run pairing, switching HUDs and Windows
Companion Beta 8 on Retail. Forever adds a DefaultUI++ profile page and
a page on the setup tip and logout fixes before the Companion page.
Other clients see only the Companion page. The first-run guide still
takes priority. The layout pages describe conditions for automatic
pairing and the separate free slot needed to apply a saved copy.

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
   changes and download options in the guide. The `COMPANION` page also shows
   the Windows Store suggestion when the player's last span qualifies. For a paired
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

The dialog compares the published Store version with the Companion that last
wrote the display handoff. Only a known older handoff adds a suggestion to
check the Store. The addon uses packaged version information. **Companion updates** opens a platform chooser with copyable addresses for the
Windows Microsoft Store listing and the public Linux GitHub releases. Verify
each destination while signed out before adding a platform. Back returns to
the current page. **Release notes** provides the matching release URL.
