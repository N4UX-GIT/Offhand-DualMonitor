# In-game release notes

The addon checks for an unseen release on its first world entry after login.
Dismissal records the full addon version in account SavedVariables, so reloads
and character swaps do not repeat the notice. Downgrades preserve a newer
acknowledgement. A saved setup handoff takes priority on that login; the notice
remains unread. The player can always reopen it with `/offhand whatsnew`.

Beta 46 has four shared pages covering addon discovery, fixed alerts, Leader
Tools and Forever fixes. A fifth page opens first on Conquest of Azeroth
and explains cursor sizing and the DragonUI modules shortcut.

Before packaging an addon release:

Lead with the change most players can use. Group features and improvements
by task, then cover key bug fixes under their own heading. Describe an
existing feature in terms of what now works better. For a fixes-only release,
use **Bug fixes** and name the symptoms players will recognize. Keep the full
change history in the changelog. Present the dialog text for review before
final packaging.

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
   the Store suggestion when the player's last span qualifies. For a paired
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
check the Store. Without version evidence the Store link stays neutral. Store availability
is packaged release information; WoW does not query the Store or inspect the
installed desktop app. The Store and release notes buttons provide copyable
addresses.
