import Foundation
import OffhandCore

func checkWindowCoverage() {
    let outer = ScreenRect(x: 10, y: 20, width: 300, height: 220)
    let fields = WindowCoverage.fields(outer: outer, titleBar: 20, displays: [D(1, 1, "Retina", 0, 0, 400, 300, 2)])
    check(fields == "width=600,height=400,displays={{x=-20,y=-40,width=800,height=600}}", "Retina title bar and signed display offsets")
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let url = root.appendingPathComponent(WindowCoverage.filename)
        let coverage = WindowCoverage()
        try coverage.update(url: url, fields: "width=1", now: 100)
        check(!FileManager.default.fileExists(atPath: url.path), "older addons receive no coverage file")
        let placeholder = "-- Offhand Companion window coverage (schema 1).\r\nOffhandCompanionWindowCoverage = nil\r\n"
        try Data(placeholder.utf8).write(to: url)
        try coverage.update(url: url, fields: "width=1", now: 100)
        try coverage.update(url: url, fields: "width=1", now: 114)
        let earlier = try String(contentsOf: url, encoding: .utf8)
        check(earlier.contains("observedAt=100,"), "stable coverage uses a heartbeat")
        try coverage.update(url: url, fields: "width=1", now: 115)
        let later = try String(contentsOf: url, encoding: .utf8)
        check(later.contains("observedAt=115,"), "stable coverage refreshes before expiry")
        try coverage.withdraw()
        let cleared = try String(contentsOf: url, encoding: .utf8)
        check(cleared.contains("OffhandCompanionWindowCoverage = nil"), "trial withdraws our measurement")
        try coverage.update(url: url, fields: "width=1", now: 116)
        let foreign = Data("-- user's file".utf8)
        try foreign.write(to: url)
        try coverage.withdraw()
        try coverage.update(url: url, fields: "width=1", now: 131)
        let retained = try Data(contentsOf: url)
        check(retained == foreign, "user's replacement survives cleanup and polling")
    } catch { check(false, "window coverage files: \(error)") }
}
