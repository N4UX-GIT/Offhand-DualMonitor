import Foundation
import OffhandCore

func checkForeverExitWatch() {
    var watch = ForeverExitWatch()
    let a = "/Games/A/_forever_"
    let b = "/Games/B/_forever_"
    let retail = "/Games/A/_retail_"
    let enabled: Set<String> = [a, b]
    check(watch.observe(running: [], enabled: enabled).isEmpty, "idle startup does not publish a snapshot")
    check(watch.observe(running: [a, b, a, retail], enabled: enabled).isEmpty, "multiple active games defer snapshot")
    check(watch.observe(running: [nil, retail], enabled: enabled).isEmpty, "an unresolved or other client still blocks the write")
    check(watch.observe(running: [], enabled: enabled) == [a, b], "the final exit flushes each observed installation once")
    check(watch.observe(running: [], enabled: enabled).isEmpty, "a second idle poll does not rewrite a snapshot")
    _ = watch.observe(running: [a, b], enabled: enabled)
    watch.forget(a)
    check(watch.observe(running: [], enabled: [b]) == [b], "turning off recovery cancels pending automatic work")
    watch.retryAfterExit(b)
    check(watch.observe(running: [retail], enabled: [b]).isEmpty &&
          watch.observe(running: [], enabled: [b]) == [b], "a game starting during publication defers work until it exits")
}
