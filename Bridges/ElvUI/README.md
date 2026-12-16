# Built-in ElvUI Bridge

Built-in Offhand bridge for **ElvUI**. `Bridge.lua` supplies facts only
(HUD, report and bag ownership roles, guidance, bag name rules and the
catalog entry; its header lists them). `Bags.lua` is the former ElvUI bag
Escape adapter of `Core/BagPersistence.lua`, moved behind the bridge contract
as a bag provider with unchanged behaviour.

## Forever HUD support

Use `/offhand elvui preview` with ElvUI 16.04 active. `Layout.lua` offers
Fit for supported visible movers. Copy from Mainhand and the Blizzard
fallback map the player, target, focus and main action bar where possible.
Both need a compatible Blizzard layout. Switching from DefaultUI++ can
lead to **Resume HUD setup** because the saved frame owners have changed.
Fit can still use the display geometry alone.

Review any excluded settings before creating a profile. ElvUI filters
settings during export. The original profile stays available in Profiles.
The Blizzard fallback saves a separate inactive account layout.
`Editor.lua` adds Fit to eligible movers in the ElvUI editor. See the
[transfer guide](../../docs/HUD-PROFILE-TRANSFER.md) for coverage and limits.

## What Bags.lua does

- On Forever, out of combat, it finds ElvUI's Bags module once and replaces
  its `CloseAllBags`: a Game Menu or Settings close on the Escape path is
  skipped while the backpack `ElvUI_ContainerFrame` is open on the workspace.
  It post-hooks `ToggleAllBags`, so a press that only looked like an open
  because Offhand cleared the native backpack bit still closes.
- The backpack leaves `UISpecialFrames` while it is open on the workspace and
  the native containers ElvUI disabled but left open are closed; on Mainhand
  it regains Escape handling.
- The generic inventory toggles are kept open while `ElvUI_ContainerFrame` is
  on the workspace.

## How core reaches it

- `bagProvider.RefreshEscape(services)` at provider order 50 in the Forever
  bag Escape pass, where core called the adapter, so the method replacement and
  hook are installed at the same moment as before.
- `GetToggleFrame()` from the workspace toggle keys.

## Evidence

The bag adapter has automated coverage in `tests/baganator-persistence.lua`
and `tests/bridges-contract.lua`. Its extraction has no separate live check.

On Forever 1.60.1.71427, Fit and the Loot / Alert Frames editor adjustment
survived reload. The [forever-16 retest](../../docs/BETA51-QA.md#december-15--forever-16-live-elvui-retest)
confirmed the active layout index fix through reload. On relog WoW
downloaded older character data. The copied ElvUI profile survived and
the account fallback became active. The generated character row was gone.
[Explicit recovery](../../docs/HUD-PROFILE-TRANSFER.md#transfer-directions)
in forever-17 retained the player edit but moved six other anchors.
The [forever-18 live retry](../../docs/BETA51-QA.md#december-15--forever-18-elvui-recovery)
restored the entire character export exactly through Reload UI.
The recovered layout was present in the logout cache but disappeared
again at the next login.
