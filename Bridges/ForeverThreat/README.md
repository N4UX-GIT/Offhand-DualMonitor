# Built-in ForeverThreat Bridge

Offhand selects the meter's default anchor from the loaded ForeverThreat implementation.
Dragging the meter to a custom position gives placement back to the player.

| Forever package | Windows moved at their defaults |
| --- | --- |
| Loyftwa 1.17.2, installed CurseForge build | Meter at centre, warning 120 units above centre, fun message 62 units above centre |
| Foxfair 1.3.3, source commit `2a98b50` | Meter at centre +250,-50 and error dump at centre |

The installed package declares `AllowLoadGameType: camelot`. Its `Core.lua` publishes
`ForeverThreat.defaults` with a centred meter, and `UI.lua` uses those saved coordinates
for `ForeverThreatFrame`. The same file creates `ForeverThreatWarningFrame` and
`ForeverThreatFunFrame`. The bridge selects this layout before matching any frames, so a
player position of +250,-50 in the Loyftwa package remains valid.

On an unspanned display each held window returns to its default. The bridge writes no
ForeverThreat settings. `/offhand diag` reports `ForeverThreatAnchors=<moved>/<total>`.

Kintrok (@DCtheGeek) contributed the Foxfair bridge. The Lua suite covers both layouts and
custom meter placement. Native Forever positioning, combat and reload checks are pending.
