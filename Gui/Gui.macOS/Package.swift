// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Gui",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .executable(name: "Gui", targets: ["Gui"]),
    ],
    targets: [
        .binaryTarget(
            name: "GhosttyVT",
            path: "Vendor/ghostty-vt.xcframework"
        ),
        .binaryTarget(
            name: "ShaderCompilerLib",
            path: "Vendor/ShaderCompiler.xcframework"
        ),
        .target(
            name: "ShaderCompiler",
            path: "Sources/ShaderCompiler",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedLibrary("c++"),
            ]
        ),
        .executableTarget(
            name: "Gui",
            dependencies: ["GhosttyVT", "ShaderCompiler", "ShaderCompilerLib"],
            path: "Sources/Gui",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ],
            linkerSettings: [
                .linkedLibrary("c++"),
                .unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "macos", "-Xlinker", "26.0", "-Xlinker", "27.3"]),
            ]
        ),
        .testTarget(
            name: "GuiTests",
            dependencies: ["Gui"],
            path: "Tests/GuiTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
