// swift-tools-version:5.10
import PackageDescription

// Cra's decisions that need no window and no Chromium: models, Arc import mapping, layout
// arithmetic. A package of its own so `swift test --package-path Packages/CraCore` builds
// and runs without vendor/engine (a target in the root package would need the engine first).
let package = Package(
    name: "CraCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "CraCore", targets: ["CraCore"]),
    ],
    targets: [
        .target(name: "CraCore"),
        .testTarget(name: "CraCoreTests", dependencies: ["CraCore"], resources: [.copy("Fixtures")]),
    ],
    swiftLanguageVersions: [.v5]
)

#if os(Linux) || os(Windows)
// Apple's Compression, for what CraCore and the shared files use of it. The desktop shell's package takes it from here.
package.products.append(.library(name: "Compression", targets: ["Compression"]))
package.targets.append(.target(name: "Compression"))
for target in package.targets where target.name.hasPrefix("CraCore") { target.dependencies.append("Compression") }
#endif
