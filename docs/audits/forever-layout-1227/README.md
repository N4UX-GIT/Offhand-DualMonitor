# Forever layout and text checks

On 2026-12-27 we tested Forever 1.60.1.71619 with Companion 2.1.9-beta.9 and a temporary copy of the working tree marked beta.49. The installed zones-border-qa1 candidate was set aside and restored after testing. This was a focused live check on an existing character. It does not renew any release receipt.

## Disabling Offhand

A temporary test addon recorded the active Edit Mode index, addon state, backup name and export length. It called the Offhand toggle handler and separately used character-specific C_AddOns.DisableAddOn followed by C_AddOns.SaveAddOns, then ReloadUI in a separate action.

* Toggling off changed layout 7 to preset 1 (Modern).
* At 2560 × 1369, saving the disable changed generated layout 8 to 1. The next load showed Offhand unloaded and layout 1 active.
* At 2544 × 716, [layout 7](layout7.jpg) changed to [preset 1 on save](disable7.jpg). [After reload](unloaded7.jpg) Offhand was unloaded and the action bar was centered. Re-enabling retained the Modern backup and 2,666-character export.

Chattynator's separately saved chat position overlapped the player frame and bars. The native selection passed, but the combined HUD still needs work. No chat settings were edited. This test did not exercise the AddOns menu clicks, character selection disable, a fresh install or custom layout import.

## Span and reload

The initial implementation reused stale font heights. DeSync reported 5 instead of 10 during expansion and Moonweaver reported 23.9 instead of 12 on return. The revised refresh uses the configured indicator size and the relevant font templates. Final Core/SpanFonts.lua SHA-256 was 15983E8F21EA7DE0D31FA8EA95C4315D59795F7224A838C871C59C5646B82A27.

| Final live sample | UIParent scale | DeSync | Map label | Moonweaver |
| --- | ---: | ---: | ---: | ---: |
| [2544 × 716](last-base.jpg) | 1.000 | 10 | 10 | 12 |
| [4000 × 2560](final-span.jpg) | 0.394 | 10 | 10 | 12 |
| [After /reload](final-reload.jpg) | 0.394 | 10 | 10 | 12 |
| [Restore Window](final-return.jpg) | 1.000 | 10 | 10 | 12 |

Crops combine regions from each capture. Readouts give GetFont height, GetStringHeight and effective scale, not physical glyph measurements. Samples used DeSyncIndicator.text, the native PlayerCoords label and the first populated Moonweaver options font string. The helper temporarily moved the latency indicator into view without resizing it. [Coordinates fit on one line](final-map.jpg). Moonweaver tabs and guide text were readable before and after reload.

The final cycle ran after reconnecting from a server disconnect with the 2560 × 1440 primary and 1440 × 2560 right display already configured. Changing from two landscape displays initially left scale at 0.640 until the required reload. A scaled single display, opposite orientation, combat and taint remain unverified. An earlier QA screenshot command passed an unavailable callback to C_Timer.After and generated a test error. Evidence came from desktop captures instead.
