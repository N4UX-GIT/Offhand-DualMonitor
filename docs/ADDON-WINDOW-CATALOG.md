# Addon window compatibility catalog

The [runtime catalog](../Core/AddonWindowCatalog.lua) is filled by the built-in
[bridges](BRIDGES.md) and starts with 23 providers on Forever (including full UI
and bag suites whose HUD/mover modules stay under their own Edit Mode or
dedicated Offhand adapters). Each entry describes a
specific window role under the addon's folder ID. Offhand's
[settings and journal adapter](../Core/CanvasAddonEscape.lua) uses the catalog
to select the existing opener observers and to check close policy after it
identifies a live root. The bag, map, and quest log entries describe existing
dedicated behavior.

| Addon | Window | Placement and saved location | Close and reopen behavior |
| --- | --- | --- | --- |
| Leatrix Maps | Settings | Leatrix owns placement | Workspace close policy for the recognized settings windows |
| Leatrix Maps | World Map | Leatrix owns map geometry | Dedicated map policy when its windowed map qualifies |
| Leatrix Plus | Settings | Leatrix owns placement | Workspace close policy for recognized settings windows |
| Leatrix Sounds | Browser and settings | Leatrix owns placement | Workspace close policy for the recognized root |
| Leveldon | Settings | Leveldon owns placement | Workspace close policy for the recognized DonCoreOptions window |
| Questdon | Quest book | Questdon owns placement | Workspace close policy for `QuestdonQuestBook`. DonCore dialogs, menus, and album view keep native Escape. |
| Platynator | Settings | Picker can remember placement for the reviewed settings root | Workspace close policy for settings. Import and confirmation dialogs follow their own rules. |
| ForeverDungeonJournal | Journal | Picker can remember placement for the reviewed journal root | Workspace close policy for the recognized journal root |
| Kerzo Classic Quest Log | Quest log | Kerzo saves the position | Dedicated Escape handling and optional reopen after reload. Explicit close clears the saved open intent. |
| Baganator | Backpack | Dedicated bag position and reload handling | Dedicated close policy for eligible workspace backpack roots |
| Bagnon | Inventory | Dedicated inventory position and reload handling | Dedicated bag policy with Bagnon's inventory manager |
| EllesmereUI Bags | Backpack | Dedicated bag handling with EllesmereUI's own geometry | Dedicated close and reload behavior subject to provider capability and input mode |
| BetterBags | Backpack and bank | Automatic popup recovery yields to the provider's position | Provider handles visibility and closure |
| RestedXP Guides | Guide window | Automatic popup recovery yields to the provider's position | Provider handles visibility and closure |
| OpenMap | World Map | OpenMap owns map geometry | Dedicated map policy when its windowed map qualifies |
| MoveAny | World Map | MoveAny owns map geometry | Dedicated map policy with current client and panel guards |
| ClassicUI Forever | World Map and Character | ClassicUI Forever owns geometry | Existing native and provider lifecycle |
| DaylightUI | Settings (`DaylightUIOptions`) | Picker can remember placement for `DaylightUIOptions` (registered via the built-in [DaylightUI bridge](../Bridges/DaylightUI/README.md)) | Native fade-on-Escape preserved (`DUI.Motion`) |
| DaylightUI (`DaylightUI_*` modules & Movers) | HUD, Edit Mode movers, bags, replacement panels | Built-in DaylightUI bridge keeps DaylightUI's own layout on Mainhand and excludes HUD/mover modules from the picker (selection pauses during DaylightUI Unlock Mode) | Native / bridge lifecycle |
| EllesmereUI (`EllesmereUI*`), ElvUI, FlareUI | Full UI suite HUD & movers | Suite owns placement (excluded from picker; dedicated bag/HUD adapters stay active) | Native / dedicated provider lifecycle |
| ArkInventory, BagSmith, Bagnaros | Inventory | Dedicated bag adapter compatibility (excluded from generic picker) | Dedicated bag Escape policy |

The workspace close policy preserves an eligible window during the game's
shared special-window close pass while the window is on Offhand and panel
persistence is enabled. The provider's explicit close remains in charge.
The existing adapter checks span, input mode, combat, root identity, and
visibility. It restores the registration when it releases the window.

The evidence is specific to the tested windows. Earlier keyboard tests on
Forever 1.60.1.70862 covered the settings timing, the journal, and Kerzo's
reload behavior. BetterBags Next and the RestedXP V2 welcome window have
position evidence on that build. Replacement bag and map policies differ by
provider, mode, and build. [Settings and journal](ADDON-WINDOW-TIMING-20261107.md) ·
[Kerzo](KERZO-RELOAD-20261107.md) · [BetterBags and RestedXP](BETTERBAGS-NEXT-RXP-V2-QA-20261110.md) ·
[Bag persistence](BAGANATOR-PERSISTENCE-2026-09-18.md) ·
[Third-party ownership notes](THIRD-PARTY-COMPATIBILITY.md)

## Remember a window

### Automatic discovery on Forever

In Forever Settings, click **Addon Tools** beside the search box.
Choose **Remember a Window** to start the workspace picker, or **Find Addon Windows**
to open the installed-addon inventory. You can also open **Panel
layout > Find Addon Windows > Browse installed addons**. Browsing works with scanning off. Search by
addon folder and use the upper arrow buttons to browse addons. The lower
buttons browse windows for the selected addon. The inventory includes
disabled and load-on-demand addons. Offhand's own folder is hidden. A built-in
integration can list known windows before the addon creates them. For DaylightUI,
choose the base folder for Character, Book, NPC and Options, `DaylightUI_Bags`
for Bag or Bank, and `DaylightUI_AuctionHouse` for the auction window. These
entries are available with scanning off. The addon keeps control of their
placement, and a manually remembered window still shows its saved rule.

Choose one of the three modes directly. A check mark identifies the active mode
for this Offhand profile. Hiding the addon list leaves that mode active.

- **Scanner off** is the default. Saved rules remain available to inspect.
- **Review windows** records eligible windows seen during this session. Open
  the windows you use normally. A fixed alert that already exists while hidden,
  with one anchor on UIParent and a size, is listed too. This mode makes no
  placement requests.
- **Center default windows on Mainhand** also creates a local rule for an
  eligible named window with one explicit, zero-offset CENTER anchor on
  UIParent and a clear user-placed flag. When spanned, the window follows
  the center of Mainhand if it fits. Returning to one window or disabling
  automatic placement restores the original anchor if the scanner still owns it.

If Offhand's popup recovery moves a default-centered window during review,
you can enable Mainhand placement while that window is still open. The
scanner recognizes the position popup recovery wrote in the current profile.
Moving the window elsewhere leaves it at your chosen position.

The window status shows what Offhand has done. **Detected** means the scanner
has seen the window. **Position remembered** marks a position saved through
the picker. **Auto-centers on Mainhand** marks active automatic placement.
An inactive automatic rule is labeled **Saved Mainhand rule**.

**Ignore this window** removes automatic placement for the selected window and
remembers its exclusion. **Allow discovery again** clears the exclusion.
Use the manual picker below to set a workspace position. Manual placements
and existing integrations take priority. Windows attributed to a supported
addon are reserved for its integration. The inventory identifies specific
windows where a bridge declares its default anchors.

The scanner checks frame name, owner and source file against the saved rule.
A changed identity needs review. Discovery pauses in combat, Edit Mode,
controller-owned UI and display transitions. It processes up to 64 frames
per discovery tick. Each profile holds up to 128 automatic rules and
exclusions combined. Reviewing a profile also keeps up to 128 observed
window identities in memory, and hidden alerts fill at most 64 of them. Anonymous alerts and protected frame trees
still need addon-specific investigation.

Inventory comes from WoW's addon API. Discovery inspects frames in the UI
as addons create them. The persisted rules are data in Offhand's profile.
Companion source-file scanning, generated Lua files, gameplay input and
network reporting are outside this implementation.

### Manual selection

On Forever with a spanned workspace, open **Panel layout** and choose
**Remember a Window**. Eligible addon windows get an outline.
Drag a window into place on Offhand and click its **+ Add** tag. Click **Done**
when finished. You can open more addon windows during the session. The **Remember a Window** keybinding
and `/offhand window` command also toggle the mode.

**Next** cycles through eligible windows and **Add** saves the focused
one. The toolbar names the focused window and shows its position in the
list. You can bind **Focus next addon window** and **Add focused addon
window** in WoW or use `/offhand window next`, `/offhand window add`,
and `/offhand window done` with the keyboard.

Offhand keeps a selected window's current position if the whole window is
already in a workspace. Otherwise it centers it in the destination workspace
if it fits.

Offhand stores the placement in the active profile and restores it the next
time the provider opens that window. To change the saved location, move the
window and select it again. Use `/offhand window list` to see remembered
windows and `/offhand window forget <window name>` to remove one.

The first version checks the global frame name, addon folder, and source
file before restoring. Pick the window again if those change. The saved
workspace needs to be present and the window needs to fit at its native
size. Learned windows keep the owning addon's close and reopen behavior.
Open windows can continue to move through the addon's own controls.

The picker works with ordinary frames that have a single UIParent anchor.
Cataloged addons can opt individual windows into placement. Platynator
settings and ForeverDungeonJournal are the initial examples. Source paths
and protected frame state can make some windows unavailable. The selection,
keyboard focus, compatibility rules, and restore logic have Lua fixture
coverage. Live mouse targeting, frame order, and protected actions still
need confirmation in the Forever client.
