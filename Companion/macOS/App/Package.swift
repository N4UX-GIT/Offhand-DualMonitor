// swift-tools-version:5.7
// Offhand Companion for macOS. Offhand and its Companion are made by N4UX.
// Build with ../build-app.sh (Apple's free command-line tools; no Xcode project needed).
import PackageDescription

let package = Package(
    name: "OffhandCompanionMac",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "OffhandCompanion", targets: ["OffhandCompanion"]),
        .executable(name: "OffhandCoreChecks", targets: ["OffhandCoreChecks"]),
    ],
    dependencies: [.package(path: "../Experiments/virtual-display")],
    targets: [
        // the layout rules and the topology file: Foundation only, checked by OffhandCoreChecks
        .target(name: "OffhandCore"),
        // the app: SwiftUI window and menu-bar item, displays, WoW's window through Accessibility
        .executableTarget(name: "OffhandCompanion", dependencies: ["OffhandCore",
            .product(name: "WorkspaceProjection", package: "virtual-display")]),
        // `swift run OffhandCoreChecks`: XCTest isn't in the command-line tools, so plain checks instead
        .executableTarget(name: "OffhandCoreChecks", dependencies: ["OffhandCore"]),
        .executableTarget(name: "OffhandWindowChecks", dependencies: ["OffhandCore"], path: "Tests/OffhandWindowChecks"),
        .testTarget(name: "OffhandCompanionTests", dependencies: ["OffhandCompanion", "OffhandCore",
            .product(name: "WorkspaceProjection", package: "virtual-display")]),
    ]
)
