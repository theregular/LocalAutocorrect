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

var dependencies: [Package.Dependency] = []

#if os(macOS)
dependencies.append(
    .package(url: "https://github.com/ml-explore/mlx-swift", from: "0.33.1")
)
dependencies.append(
    .package(url: "https://github.com/ml-explore/mlx-swift-lm", from: "3.32.3")
)
dependencies.append(
    .package(url: "https://github.com/huggingface/swift-transformers", from: "1.0.0")
)
dependencies.append(
    .package(url: "https://github.com/huggingface/swift-huggingface", from: "0.9.0")
)
products.append(.executable(name: "LocalAutocorrect", targets: ["LocalAutocorrect"]))
targets.append(
    .executableTarget(
        name: "LocalAutocorrect",
        dependencies: [
            "TypingIntelligence",
            .product(name: "MLX", package: "mlx-swift"),
            .product(name: "MLXLLM", package: "mlx-swift-lm"),
            .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
            .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
            .product(name: "Tokenizers", package: "swift-transformers"),
            .product(name: "HuggingFace", package: "swift-huggingface"),
        ],
        path: "Sources/LocalAutocorrect",
        linkerSettings: [
            .linkedFramework("AppKit"),
            .linkedFramework("SwiftUI"),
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
        .macOS(.v14),
    ],
    products: products,
    dependencies: dependencies,
    targets: targets
)
