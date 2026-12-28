// swift-tools-version: 6.2
import Foundation
import PackageDescription

let packageDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().path
let guiCoreFFISystemDir = "\(packageDir)/Vendor/GuiCoreFFI-system"

let package = Package(
    name: "GuiCore",
    platforms: [
        .macOS(.v26),
    ],
    products: [
        .library(name: "GuiCore", targets: ["GuiCore"]),
    ],
    targets: [
        .binaryTarget(
            name: "GhosttyVT",
            path: "Vendor/ghostty-vt.xcframework"
        ),
        // System-library layout staged by build-xcframework.sh for the same Rust staticlib
        // (avoids SwiftPM's ProcessXCFramework module.modulemap collision between two
        // binaryTargets; Vendor/GuiCoreFFI.xcframework is also produced for Xcode use).
        .systemLibrary(
            name: "GuiCoreFFI",
            path: "Vendor/GuiCoreFFI-system"
        ),
        .target(
            name: "GuiCore",
            dependencies: ["GuiCoreFFI", "GhosttyVT"],
            path: "Sources/GuiCore",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ],
            linkerSettings: [
                .unsafeFlags(["\(guiCoreFFISystemDir)/libguicore.a"]),
            ]
        ),
        .testTarget(
            name: "GuiCoreTests",
            dependencies: ["GuiCore", "GhosttyVT", "GuiCoreFFI"],
            path: "Tests/GuiCoreTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
