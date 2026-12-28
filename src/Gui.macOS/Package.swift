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
        .executable(name: "Gui", targets: ["Gui"]),
    ],
    targets: [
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
        .executableTarget(
            name: "Gui",
            dependencies: ["ShaderCompiler", "ShaderCompilerLib", "GuiCoreFFI"],
            path: "Sources/Gui",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ],
            linkerSettings: [
                .linkedLibrary("c++"),
                .unsafeFlags([
                    "\(guiCoreFFIDir)/libguicore.a",
                ]),
                .unsafeFlags(["-Xlinker", "-platform_version", "-Xlinker", "macos", "-Xlinker", "26.0", "-Xlinker", "27.3"]),
            ]
        ),
        .testTarget(
            name: "GuiTests",
            dependencies: ["Gui", "GuiCoreFFI"],
            path: "Tests/GuiTests",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ]
        ),
    ]
)
