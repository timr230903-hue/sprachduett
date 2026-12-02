// swift-tools-version:6.0
// Plattformneutraler Fachkern von Sprachduett. Keine Abhängigkeit zu SwiftUI, CloudKit oder SwiftData.
import PackageDescription

let package = Package(
    name: "SprachduettKit",
    defaultLocalization: "de",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "DuettContent", targets: ["DuettContent"]),
        .library(name: "DuettCore", targets: ["DuettCore"]),
    ],
    targets: [
        .target(name: "DuettContent"),
        .target(name: "DuettCore", dependencies: ["DuettContent"]),
        .testTarget(name: "DuettContentTests", dependencies: ["DuettContent"]),
        .testTarget(name: "DuettCoreTests", dependencies: ["DuettCore", "DuettContent"]),
    ],
    swiftLanguageModes: [.v6]
)
