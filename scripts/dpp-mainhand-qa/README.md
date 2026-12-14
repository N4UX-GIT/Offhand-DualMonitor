# DefaultUI++ 0.8.2 Mainhand QA trial 3

Local Forever 1.60.1.71346 experiment with Offhand suite-hud-6. These
development files stay outside the addon ZIP. A vendor update can replace
the patch. Do not apply it to another revision. Seek a supported viewport
input for DPP before considering a public integration.

The staged changes read fresh Mainhand bounds and listen for Offhand
geometry changes. DPP fits in display-local units and projects generated
anchors back to its canvas zones. Its own placement, pixel snapping,
combat scheduling, Move Frames coordinates and stored overrides remain
in control. Chat and bag workspace defaults stay on the canvas. An
existing override outside Mainhand can still override a template.
The setup illustration uses Mainhand's aspect ratio. No changes to TOCs,
profiles, account settings, UIParent, or Companion files are required.

Trial 2 also lets Centered account for a saved Action Bar 2 across the
middle within one row of the stack. DPP uses the measured top for its
generated small bars, grid and cast calculations. Detached rows stay
independent. For Compact, the StatusBars module gets the loose strip's
size when it requests the absent band. Both changes require Mainhand.
Trial 3 maps the Player and Target into the full layout miniature once
the matching hover solve is available. It uses solved frame bounds and
stored canvas anchors, including a saved Centered Player position.
Compact's miniature cast bar stays above the pair and Side's grid follows
the Player edge. Other pieces, role presets and sketches remain diagrams.
The setup picture can briefly show the template during the hover delay.
Unsupported or off-display positions keep their illustrative fallback.

The current backup includes six vendor originals, the matching tools
and a separate trial-2 snapshot of the previous installation.

From the checkout, set `$d` to the Forever DefaultUIPlusPlus folder.
Running `python scripts/dpp-mainhand-qa/patch.py "$d"` against stock
files only runs a staged replay. With explicit approval, adding
`--install "$backup"` creates a new external backup of the six
affected files and matching tools. Installation follows successful hash,
syntax and replay checks.
Use a new backup folder for each trial.

For the installed trial the original files and a matching copy of the
tools are together. In PowerShell, verify with

```powershell
$d = 'C:/Games/World of Warcraft/_forever_/Interface/AddOns/DefaultUIPlusPlus'
$backup = 'C:/Users/NAUX/.codex/backups/Offhand/Forever-DPP-0.8.2-before-mainhand-3-20261214'
python "$backup/patch.py" "$d" --verify "$backup"
```

To revert this trial using the same variables, run
`python "$backup/patch.py" "$d" --restore "$backup"` and reload the UI.
The restore refuses to overwrite a different build. Keep the backup if
any check fails. See [live checks](../../docs/COMPATIBILITY.md#december-14-defaultui-mainhand-trial-3).

The replay runs the installed solver with nominal kits, example arrangements,
synthetic geometry and mock frames. It checks direct generated zone
placements against the independent 2560 by 1440 display, fallback minimap,
workspace defaults, raised and detached saved rows, stance and group
clearance, Compact status size, scale, callbacks and invalid geometry.
The picture checks run the DPP compositions and layout with mock drawing
frames. They cover the six templates, saved position changes, hide and
show, geometry changes and unspan. The replay does not simulate every module, live secure frames, mouse hover, the
camera, or the full pack apply and restore sequence.
