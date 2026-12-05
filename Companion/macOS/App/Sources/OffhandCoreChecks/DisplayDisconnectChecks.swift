import Foundation
import OffhandCore

func checkDisplayDisconnect() {
    let main = Display(number: 1, id: 10, name: "Built-in", frame: ScreenRect(x: 0, y: 0, width: 1800, height: 1000),
                       scale: 2, isPrimary: true, persistentID: "main")
    let work = Display(number: 2, id: 20, name: "External", frame: ScreenRect(x: -1600, y: 0, width: 1600, height: 900),
                       scale: 1, isPrimary: false, persistentID: "external")
    let spare = Display(number: 3, id: 30, name: "Spare", frame: ScreenRect(x: 1800, y: 0, width: 1280, height: 720),
                        scale: 1, isPrimary: false, persistentID: "spare")
    let selected = [main, work], previous = selected + [spare]
    let confirmed = ScreenRect(x: -1600, y: 24, width: 3400, height: 976)
    func decision(_ current: [Display], _ window: ScreenRect?) -> DisplayDisconnect.Decision {
        DisplayDisconnect.decision(selected: selected, previous: previous, current: current,
                                   confirmedAX: confirmed, observedAX: window)
    }
    check(decision([main, spare], confirmed) == .restore, "missing workspace can restore when the primary and owned AX frame stay fixed")
    check(decision(selected, confirmed) == .unaffected, "unplugging an unselected monitor leaves the WoW span alone")
    check(decision(previous, confirmed) == .unaffected, "reconnected displays need no disconnect recovery")
    var moved = confirmed
    moved.y += 1
    check(decision([main], moved) == .review && decision([main], nil) == .review, "changed and unreadable windows require review")
    var primary = work
    primary.isPrimary = true
    primary.frame.x = 0
    check(decision([primary], confirmed) == .review, "a changed primary and AX origin require manual restore")
    var resized = main
    resized.frame.height -= 30
    check(decision([resized], confirmed) == .review, "primary mode changed during disconnect")
    check(decision([spare], confirmed) == .review && decision([], confirmed) == .review, "no surviving selected display")
    var duplicate = main
    duplicate.id = 55
    check(decision([main, duplicate], confirmed) == .review, "refuse ambiguous physical display identities")

    let unique = "OffhandDisconnect-" + UUID().uuidString
    let file = FileManager.default.temporaryDirectory.appendingPathComponent(unique)
    guard let defaults = UserDefaults(suiteName: unique) else { check(false, "isolated disconnect preferences"); return }
    let bridge = ManagedTopology(file: file, defaults: defaults)
    defer {
        try? FileManager.default.removeItem(at: file)
        defaults.removePersistentDomain(forName: unique)
    }
    let a = ManagedTopology.Access(session: "a", launchedAt: Date(), sessions: ["a"])
    let shared = ManagedTopology.Access(session: "a", launchedAt: Date(), sessions: ["a", "b"])
    let b = ManagedTopology.Access(session: "b", launchedAt: Date(), sessions: ["b"])
    let bytes = Data("A".utf8)
    do {
        try bridge.write("A", replacing: bridge.snapshot(), as: a) { try Data($0.utf8).write(to: file) }
        let owned = try bridge.ownsCurrent(bytes, as: a)
        let another = try bridge.ownsCurrent(bytes, as: b)
        let ambiguous = try bridge.ownsCurrent(bytes, as: shared)
        check(owned && !another && !ambiguous, "disconnect ownership requires the same sole WoW session")
        try Data("edited".utf8).write(to: file)
        let changed = try bridge.ownsCurrent(bytes, as: a)
        try FileManager.default.removeItem(at: file)
        let missing = try bridge.ownsCurrent(bytes, as: a)
        check(!changed && !missing, "disconnect recovery preserves edited or missing bridge files")
    } catch { check(false, "disconnect ownership check failed: \(error)") }
}
