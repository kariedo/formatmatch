// swift-tools-version: 6.0
import PackageDescription

let package = Package(
  name: "FormatMatch",
  platforms: [.macOS("15.4")],
  targets: [
    .target(name: "FormatMatchCore"),
    .executableTarget(name: "FormatMatch", dependencies: ["FormatMatchCore"]),
    .testTarget(name: "FormatMatchCoreTests", dependencies: ["FormatMatchCore"]),
  ]
)
