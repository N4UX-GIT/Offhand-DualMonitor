import Foundation
import OffhandCore

func checkGraphicsRecovery() {
    let prior = ScreenRect(x: 120, y: 60, width: 1280, height: 720)
    let target = ScreenRect(x: -1600, y: 0, width: 3520, height: 1080)
    check(GraphicsResetRecovery.supports(clientFolder: "_retail_") && GraphicsResetRecovery.supports(clientFolder: "_ANNIVERSARY_"),
          "graphics reset recovery client scope")
    for other in ["_forever_", "_classic_", "_classic_era_", "_ptr_", "retail", "_retail_/other"] {
        check(!GraphicsResetRecovery.supports(clientFolder: other), "excluded graphics recovery client " + other)
    }
    check(GraphicsResetRecovery(original: target, target: target) == nil, "no reset signature when original size equals span")
    guard let r = GraphicsResetRecovery(original: prior, target: target) else { check(false, "distinct window sizes"); return }
    r.observe(target, now: 0)
    r.observe(target, now: 1)
    check(r.state == .confirming, "recovery waits for initial stable span")
    r.observe(target, now: 2)
    check(r.state == .armed, "stable confirmed frame arms recovery")
    var observed: ScreenRect? = prior
    var calls = 0
    func set(_ frame: ScreenRect) { calls += 1; observed = frame }
    r.observe(prior, now: 3)
    check(!r.reapply(now: 3, read: { observed }, set: set) && calls == 0, "one size sample cannot move the window")
    r.observe(prior, now: 5)
    r.observe(prior, now: 6)
    check(r.state == .offered && calls == 0, "stable old size only offers recovery")
    check(r.reapply(now: 6, read: { observed }, set: set) && observed == target && calls == 1,
          "confirmed recovery sets and re-reads the exact span")
    r.observe(target, now: 11)
    check(r.state == .verifying && !r.reapply(now: 11, read: { observed }, set: set), "cooldown prevents another move")
    r.observe(target, now: 16)
    check(r.state == .armed, "restored span re-arms after stable readback and cooldown")
    for t in [20.0, 40.0] {
        observed = prior
        r.observe(prior, now: t)
        r.observe(prior, now: t + 2)
        check(r.reapply(now: t + 2, read: { observed }, set: set), "another confirmed recovery within budget")
        r.observe(target, now: t + 12)
    }
    r.observe(prior, now: 55)
    r.observe(prior, now: 57)
    check(r.state == .stopped && calls == 3, "fourth reset within five minutes stops recovery")

    func offered() -> GraphicsResetRecovery {
        let policy = GraphicsResetRecovery(original: prior, target: target)!
        policy.observe(target, now: 0)
        policy.observe(target, now: 2)
        policy.observe(prior, now: 4)
        policy.observe(prior, now: 6)
        return policy
    }
    let lost = offered()
    check(!lost.reapply(now: 7, read: { nil }, set: set) && calls == 3 && lost.state == .stopped,
          "lost session, bridge or frame on acceptance cancels before a write")
    let moved = offered()
    var another = prior
    another.x += 1
    check(!moved.reapply(now: 7, read: { another }, set: set) && calls == 3, "a different location cancels the old offer")
    let declined = offered()
    declined.observe(target, now: 8)
    check(declined.state == .armed && !declined.reapply(now: 8, read: { prior }, set: set),
          "a game that returns on its own withdraws the offer")
    let failed = offered()
    check(!failed.reapply(now: 7, read: { prior }, set: { _ in }) && failed.state == .stopped,
          "failed native readback stops the attempt")
    let unsteady = offered()
    observed = prior
    _ = unsteady.reapply(now: 7, read: { observed }, set: set)
    unsteady.observe(prior, now: 10)
    unsteady.observe(prior, now: 27)
    check(unsteady.state == .stopped, "unstable recovery stops after twenty seconds")
    let resized = GraphicsResetRecovery(original: prior, target: target)!
    resized.observe(target, now: 0)
    resized.observe(target, now: 2)
    another.width += 1
    resized.observe(another, now: 5)
    check(resized.state == .armed, "a transient intermediate frame does not consume the recovery")
    resized.observe(another, now: 7)
    check(resized.state == .stopped, "other manual resizes do not create offers")
    let rolling = offered()
    observed = prior
    _ = rolling.reapply(now: 7, read: { observed }, set: set)
    rolling.observe(target, now: 17)
    for t in [290.0, 303.0, 316.0] {
        observed = prior
        rolling.observe(prior, now: t)
        rolling.observe(prior, now: t + 2)
        check(rolling.reapply(now: t + 2, read: { observed }, set: set), "attempt budget uses a rolling five-minute window")
        rolling.observe(target, now: t + 12)
    }
}
