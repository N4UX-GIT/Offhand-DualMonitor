# DeSync display changes before reload

Forever 1.60.1.71619 with Companion 2.1.9-beta.9 and DeSync 1.0.16. The test used a temporary installation of the working tree marked beta.49. The previous [single-display run](../forever-chat-1227/README.md) measured size 5.5 instead of 10 before reload.

On the first resize the previous topology can still be loaded and the viewport can report no span. The normal span refresh then exits. The new resize handler checks the latency label against DeSync's active profile immediately, on the next frame and after the existing display debounce. It skips correctly sized text and does not depend on span detection.

| Live transition | UI scale | Configured / reported size |
| --- | ---: | ---: |
| [2544 × 716 window](window.jpg) | 1.000 | 10 / 10 |
| [2560 × 1440 single-display split before reload](pre-reload.jpg) | 0.640 | 10 / 10 |
| [Restore Window before reload](reverse.jpg) | 1.000 | 10 / 10 |
| [Repeat split before reload](repeat.jpg) | 0.640 | 10 / 10 |
| [Single-display split after reload](reloaded.jpg) | 0.434 | 10 / 10 |
| 4000 × 2560 with portrait workspace before reload | 0.640 | 10 / 10 |
| [Return to original window](return.jpg) | 1.000 | 10 / 10 |

The temporary observer anchored the real indicator near the readout without changing its font. Starting one second after entering the world, it compared GetFont height to indicatorTextSize on each out-of-combat OnUpdate. It counted differences greater than 0.01 and logged changes only. The [sample log](samples.txt) records zero mismatches in both sessions. Frame numbers restart at reload. The portrait result comes from the log because the readout was outside the captured display. GetStringHeight measures the text block in UI units, not individual pixel heights.

The temporary observer and test installation were removed. This focused run did not test protected combat transitions or change OS display scaling. A changed Companion topology still requires reload for layout placement.
