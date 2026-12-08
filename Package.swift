// swift-tools-version: 6.3

import PackageDescription

let package = Package(
    name: "Mumla",
    platforms: [
        .macOS(.v14),
        .iOS(.v17),
        .watchOS(.v10)
    ],
    products: [
        .library(name: "MumlaCore", targets: ["MumlaCore"]),
        .library(name: "MumlaAudio", targets: ["MumlaAudio"]),
        .library(name: "MumlaUI", targets: ["MumlaUI"]),
        .library(name: "MumlaFormatting", targets: ["MumlaFormatting"]),
        .library(name: "MumlaAirband", targets: ["MumlaAirband"]),
        .executable(name: "mumla-mac", targets: ["MumlaMac"]),
        .executable(name: "mumla-phase0", targets: ["MumlaPhase0CLI"]),
        .executable(name: "mumla-model-probe", targets: ["MumlaModelProbe"])
    ],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.17.3"),
        .package(url: "https://github.com/sparkle-project/Sparkle.git", exact: "2.10.0"),
        .package(url: "https://github.com/ml-explore/mlx-swift-lm.git", exact: "3.32.3", traits: []),
        .package(url: "https://github.com/ml-explore/mlx-swift", exact: "0.32.3"),
        .package(url: "https://github.com/huggingface/swift-transformers.git", exact: "1.3.0")
    ],
    targets: [
        .target(name: "MumlaCore"),
        .target(name: "MumlaUI", dependencies: ["MumlaCore"], resources: [.process("Resources")]),
        .target(name: "MumlaFormatting", dependencies: [
            "MumlaCore", "MumlaUI",
            .product(name: "MLX", package: "mlx-swift", condition: .when(platforms: [.macOS])),
            .product(name: "MLXLLM", package: "mlx-swift-lm", condition: .when(platforms: [.macOS])),
            .product(name: "MLXLMCommon", package: "mlx-swift-lm", condition: .when(platforms: [.macOS])),
            .product(name: "Tokenizers", package: "swift-transformers", condition: .when(platforms: [.macOS]))
        ]),
        .target(
            name: "MumlaAudio",
            dependencies: [
                "MumlaCore",
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        ),
        // AirPods High Stereo engine, vendored from Airband (MIT). See THIRD_PARTY_NOTICES.md.
        .target(
            name: "MumlaAirband",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [
                .linkedFramework("CoreAudio", .when(platforms: [.macOS])),
                .linkedFramework("AudioToolbox", .when(platforms: [.macOS])),
                .linkedFramework("IOKit", .when(platforms: [.macOS]))
            ]
        ),
        .executableTarget(
            name: "MumlaMac",
            dependencies: [
                "MumlaCore",
                "MumlaAudio",
                "MumlaAirband",
                "MumlaUI",
                "MumlaFormatting",
                .product(name: "Sparkle", package: "Sparkle", condition: .when(platforms: [.macOS]))
            ],
            swiftSettings: [.define("MUMLA_DIRECT_UPDATES", .when(platforms: [.macOS]))]
        ),
        .executableTarget(
            name: "MumlaPhase0CLI",
            dependencies: ["MumlaCore"]
        ),
        .executableTarget(
            name: "MumlaModelProbe",
            dependencies: [
                "MumlaCore",
                .product(name: "FluidAudio", package: "FluidAudio")
            ]
        ),
        .testTarget(name: "MumlaMacTests", dependencies: [
            "MumlaMac", "MumlaCore", "MumlaAudio", "MumlaUI",
            .product(name: "FluidAudio", package: "FluidAudio")
        ]),
        .testTarget(
            name: "MumlaAirbandTests",
            dependencies: ["MumlaAirband"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "MumlaFormattingTests", dependencies: [
            "MumlaFormatting", "MumlaCore",
            .product(name: "MLX", package: "mlx-swift", condition: .when(platforms: [.macOS]))
        ]),
        .testTarget(
            name: "MumlaCoreTests",
            dependencies: ["MumlaCore"],
            resources: [.process("Fixtures")]
        )
    ]
)
