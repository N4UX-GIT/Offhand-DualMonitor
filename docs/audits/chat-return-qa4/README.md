# Chattynator return to dual displays

27 December 2026 · Forever 1.60.1.71619 · Moonweaver · Offhand 2.1.5-beta.55 zones-border-layout-qa4 · Companion 2.1.9-beta.9 · Chattynator 250

The assigned panel wrapped the temporary BOTTOMLEFT point before HUD confirmation. QA3 skipped saving while the panel was active. QA4 releases the owned panel reference, restores the UIParent point through Chattynator’s SavePosition and reapplies the assignment.

## Live checks

- [Initial window](initial.jpg) at 2544 × 716 and scale 1.000 showed BOTTOM (-270.7, 16.8). Apply Layout selected Modern and moved chat to [BOTTOMLEFT (8, 40)](fallback.jpg).
- At 5120 × 1440 and scale 0.700, the [assigned panel](panel-before.jpg) retained horizontal bounds 1695–2195 as HUD 7 [restored BOTTOM](panel-after.jpg) and cleared recovery. UIParent had the original point after [Restore Window](released.jpg) and [reload](reloaded.jpg).
- Repeated with a [reload while temporary](pending-reload.jpg). The [pending panel](return-pending.jpg) recovered the [same anchor](return-confirmed.jpg). After exit on the span, Chattynator saved BOTTOM, UIParent, BOTTOM, -270.7341918945313, 16.82315635681152. Original X was -270.734130859375. Neither temporary record remained.
- A temporary key activated the visible return prompt’s confirmation because the span was clipped in desktop capture. Both reloads took place in the restored window. No new BugGrabber entry observed. Helper removed, window resolution and Offhand settings restored, QA4 left installed.

301 Lua suites, 18 checker tests, 4 bridge tests, bridge audit and installed comparison passed. Provider replay used Chattynator 250 and covered failed-save rollback. This targeted out-of-combat check excludes detached chat windows and the full release pass.
