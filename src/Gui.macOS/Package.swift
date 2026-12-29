// swift-tools-version: 6.2
import Foundation
import PackageDescription

let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let guiCoreFFIDir = "\(packageDir)/Vendor/GuiCoreFFI-system"

let package = Package(
    name: "Gui",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .library(name: "GuiCore", targets: ["GuiCore"]),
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
        .systemLibrary(
            name: "GuiCoreFFI",
            path: "Vendor/GuiCoreFFI-system"
        ),
        .target(
            name: "ShaderCompiler",
            path: "Sources/ShaderCompiler",
            publicHeadersPath: "include",
            linkerSettings: [
                .linkedLibrary("c++"),
            ]
        ),
        .target(
            name: "GuiCore",
            dependencies: ["GuiCoreFFI"],
            path: "Sources/GuiCore",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ],
            linkerSettings: [
                .unsafeFlags(["\(guiCoreFFIDir)/libguicore.a"]),
            ]
        ),
        .executableTarget(
            name: "Gui",
            dependencies: ["GuiCore", "GuiCoreFFI", "ShaderCompiler", "ShaderCompilerLib"],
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
            name: "GuiCoreTests",
            dependencies: ["GuiCore", "GuiCoreFFI", "GhosttyVT"],
            path: "Tests/GuiCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
        .testTarget(
            name: "GuiTests",
            dependencies: ["Gui", "GuiCore", "GuiCoreFFI"],
            path: "Tests/GuiTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
