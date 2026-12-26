// swift-tools-version: 5.9
import PackageDescription

var products: [Product] = [
    .library(name: "TypingIntelligence", targets: ["TypingIntelligence"]),
]

var targets: [Target] = [
    .target(
        name: "TypingIntelligence",
        path: "Sources/TypingIntelligence"
    ),
    .testTarget(
        name: "TypingIntelligenceTests",
        dependencies: ["TypingIntelligence"],
        path: "Tests/TypingIntelligenceTests"
    ),
]

#if os(macOS)
products.append(.executable(name: "LocalAutocorrect", targets: ["LocalAutocorrect"]))
targets.append(
    .executableTarget(
        name: "LocalAutocorrect",
        dependencies: ["TypingIntelligence"],
        path: "Sources/LocalAutocorrect",
        linkerSettings: [
            .linkedFramework("AppKit"),
            .linkedFramework("CoreGraphics"),
            .linkedFramework("ApplicationServices"),
            .linkedFramework("Carbon"),
        ]
    )
)
#endif

let package = Package(
    name: "LocalAutocorrect",
    platforms: [
        .macOS(.v13),
    ],
    products: products,
    targets: targets
)
