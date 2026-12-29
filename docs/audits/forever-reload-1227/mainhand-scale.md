# Mainhand layout persistence on Forever

On 27 December 2026, the corrected QA5 candidate kept the player and target midpoint at **x=3840** after creating and refreshing a temporary layout, reloading with the normal addons, and reloading with Blizzard modules alone. The first candidate missed the stock center by 110 pixels.

## Live comparison

Forever 1.60.1.71619 ran on two 2560 Ã— 1440 displays at 96 DPI. Display 1 was the right Mainhand. Companion 2.1.9-beta.9 applied the same 5120 Ã— 1440 span on each launch. Before spanning, the 2560 Ã— 1440 windowed setting produced a 2405 Ã— 1353 drawable on Display 1. Render scale was 100%.

| Stage | Player x | Target x | Midpoint x | Saved horizontal offsets in UI units |
| --- | ---: | ---: | ---: | --- |
| First candidate, create and refresh | 3294 | 4386 | 3840 | 675.24 and 1275.24 |
| First candidate, stock reload | 3231 | 4230 | 3730 | 675.24 and 1275.24 |
| Corrected candidate, create and refresh | 3294 | 4386 | 3840 | 766.67 and 1366.67 |
| Corrected candidate, both normal reloads | 3294 | 4386 | 3840 | 766.67 and 1366.67 |
| Corrected candidate, stock reload | 3341 | 4339 | 3840 | 766.67 and 1366.67 |

Positions are physical pixels from the left edge of the span, rounded independently. The target was hidden. A temporary diagnostic read both frame centers with the normal addons. After the change to stock and a further stock-only `/reload`, Blizzard's `/dump` reported slot 9 and UIParent width 4266.7. The player and target centers in UI units changed from 2692.6 and 3524.6 to 2784.0 and 3616.0. All three effective scales were 0.64. The midpoint calculation uses the mean of the unrounded centers multiplied by the ratio of physical width to UI width.

## Why the first save missed

Offhand used a 0.70 HUD scale and UIParent width 3901.0. Its quarter-width translation was 975.24 UI units. Stock needed 1066.67 units for the same physical distance. The candidate scales the monitor translation by the ratio of applied to original root scale. It retains Modern's 600-unit gap and 250-unit height above the game edge. The default micro menu that anchors the combined action bar uses the same translation. The serialized offsets after exit were 766.7, 1366.7 and 1183.2.

The temporary controls invoked Offhand's layout generator with an empty in-memory character layout record for creation. The original native rows remained present. Each pass used the next free character slot, restored only its player and target defaults to âˆ’300 and +300, then called the regular refresh path. Both flags returned to custom. The 22 normal selections included three Blizzard modules. The diagnostic counted 18 of the 19 enabled third-party components as loaded. All third-party selections were disabled for stock. After the disable hook ran, the test explicitly reselected the temporary layout to keep the comparison matched.

## Restoration and limits

The live candidate used the QA5 Beta 55 source and a temporary diagnostic panel. The older development checkout has separate runtime placement code and was tested in simulation. The QA5 suite passed 302 Lua suites and 18 checker tests. The development checkout passed 268 Lua suites and 17 checker tests. The existing backpack and workspace release checks still need separate live runs.

During cleanup, restoring the original Offhand preferences before removing the temporary Blizzard row left that row without its scale record. Its midpoint was x=3960 with the scaled HUD enabled. This bounds the result to generated layouts that retain their Offhand record, or stock layouts at the native scale. This run did not test a replacement unit-frame suite, combat, a visible target or other monitor arrangements.

Restoration selected slot 7 and removed only temporary slot 9. The five original custom rows remained, with slot 8 preferred by Offhand. Both Edit Mode cache files matched the original bytes after the client exited, before file restoration. All 294 installed Lua, XML and TOC files, 33 protected settings files and the 22 normal selections matched afterward. BugGrabber had no new records. The launcher and Companion remained open.
