# Interactive desk with selectable layouts

31 December 2026 · Private revision of [the first desk concept](website-update-2-desk.md). [Open the new desk](../../Website/desk/index.html). The original desk is saved as `fa4fc73c` on `codex/website-desk-original`. The photo-led homepage remains at `778d9604` on `codex/website-update-1`.

## What to review

- The header mirrors the [live homepage](https://www.offhandwow.com/) branding, Beta badge, tagline, menu destinations and CurseForge mark. Ko-fi and Discord have direct icon links. On narrow screens, Menu includes Help center. The progress bar stays in the same document.
- Choose portrait, side by side, stacked, three screens or a single ultrawide split. Swap changes sides or vertical order. Layout choice changes the preview, placement diagram and relevant Companion instructions for this visit. Only the actual Companion and game change a player's setup.
- Three screens shows a game and workspace pair with a third desktop available for the Companion or other apps. Open its example to see Multiple workspaces. The ultrawide mode illustrates a single split screen. The compact preview stays available below the opening copy on phones and when the full desk does not fit.
- **Play tour** opens the original eleven-scene animation in place. With reduced motion it opens on the separation example with manual choices. **In-game video** opens the separate recording. Both are opt-in and closing the viewer unloads the media.
- Open the setup screenshots to see the full guide, Windowed step, selected placement method and confirmation or calibration. These are existing examples from the project. The study background is a new generated illustration, encoded as a 225 KB JPEG. The original game and player photos are untouched.

## Local checks

Use `python tests/website-desk.py --browser chromium`, then repeat with `firefox` and `webkit`. The test covers toolbar and menu access, tour entry and playback, five arrangements and their reversed positions, placement examples, all three methods, reduced motion, screen changes, resizing, video cleanup, photo and guide viewers, navigation and the readable fallback. Also run `node tests/website-integrity.mjs`, `python tests/website-first-map.py` and `python tests/website-setup-tour.py` for the original pages.

The build-specific knowledge query for Forever 1.60.1.71619 returned no exact layout guidance. The checked-in [Companion guide](../../Website/companion.html#first-setup), [custom workspaces](../../Website/custom-workspaces.html), [manual guide](../../Website/manual-spanning.html) and [existing tour](../../Website/demonstration.html#layout-tour) supply the examples. No changes to the add-on, Companion, listing or public downloads. Live publishing, real-device and player review remain separate.
