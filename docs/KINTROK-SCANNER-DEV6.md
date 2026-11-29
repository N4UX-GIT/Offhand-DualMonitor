# Kintrok’s Forever test pass

Use **Offhand 2.1.5 Beta 44 revision 2, QA scanner-dev6**. This addon-only build combines the seven Forever bridges from PR #145, Blizzard window placement from #156 and #157, and the scanner and dialog changes tested on Moonweaver.

## Install and identify the build

1. Close WoW. Keep a copy of the installed `_forever_/Interface/AddOns/Offhand` folder and the account and character Offhand SavedVariables if you want to restore your exact starting state.
2. Extract the ZIP under `_forever_/Interface/AddOns`. Check that `Offhand/Offhand_Forever.toc` is directly inside the addon folder. Use your usual Companion and display layout.
3. At character selection, look for **[QA scanner-dev6]** in the Offhand addon title. In game, open `/offhand`. If you normally span displays with Companion, apply your usual layout before testing placement.

The ZIP is `Offhand-v2.1.5-beta.44-r2-scanner-dev6.zip`. Its SHA-256 is `13a01b27aff9ebe6878d78a8e934d69bb3a78da1f604bdc4881308e289a3efc5`. To reproduce it from the tested runtime commit `d3a7303` on Windows, run `./package.ps1 -AddonOnly -Version 2.1.5-beta.44-r2 -CandidateId scanner-dev6`. The result is under `dist/scanner-dev6/`.

## What to try

| Check | Action and expected result |
| --- | --- |
| Discover a window | Choose **Addon Tools** beside Search, then **Find Addon Windows**. With **Scanner off**, browse or search by addon folder. Choose **Review windows**, then open an ordinary addon window, such as BugSack. Leave it visible for a few seconds. Find its entry and check that the active mode, status, and next step make sense. Review itself should leave the window where it opened. |
| Test automatic placement | With WoW spanned and an eligible default-centered window open, choose **Center default windows on Mainhand**. It should center on the game display. Switch back to Review and check its original placement. Test a window you have already dragged and a bridge-managed window too. Their existing placement should take priority. |
| Remember a position | Open an eligible addon window, choose **Addon Tools → Remember a Window**, drag it onto Offhand, and click **+ Add**, then **Done**. Close and reopen it. Check that the window returns to the saved spot. |
| Compare the borders | In **Appearance**, select your usual theme and trim. Compare Settings with **Addon Tools**, the **Window Setup** guide, and the **Auto-Setup Wizard**. Open the same dialogs after switching to **Blizzard Slate**. The outer borders should follow the selected style, and the guide and wizard title bars should follow the trim. You can close each at its first screen. |
| Exercise a bridge during ordinary play | Pick one addon you use. Examples include a real Beastfinder or RareScanner alert, a fishing skill increase, or a player-dragged Forever Ledger window. Check which monitor it uses, then restore and re-span. For popup coverage, try a naturally occurring group invite and its normal dismissal. Record which event you actually observed. |

For a discrepancy, include the QA label, WoW build and language, addon name and version, UI scale, theme and trim, monitor arrangement, scanner mode, and the shortest sequence that reproduces it. A cropped before/after screenshot or the first Lua error is especially helpful. For a clarity issue, tell us which control you expected to use and what you expected it to do.

To roll back, close WoW and restore the addon folder and Offhand settings you backed up. [Prior live results and remaining cases](COMPATIBILITY.md#forever-addon-scanner-development-candidate)
