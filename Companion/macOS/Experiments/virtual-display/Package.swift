// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "WorkspaceProjection",
    platforms: [.macOS(.v13)],
    products: [.library(name: "WorkspaceProjection", targets: ["WorkspaceProjection"])],
    targets: [.target(name: "WorkspaceProjection", path: "native", exclude: ["Session.swift", "main.swift"])]
)
