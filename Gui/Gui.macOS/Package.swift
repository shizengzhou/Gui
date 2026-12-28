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
        .executableTarget(
            name: "Gui",
            dependencies: ["GhosttyVT", "ShaderCompiler", "ShaderCompilerLib", "GuiCoreFFI"],
            path: "Sources/Gui",
            swiftSettings: [
                .swiftLanguageMode(.v5),
            ],
            linkerSettings: [
                .linkedLibrary("c++"),
                .unsafeFlags([
                    "\(guiCoreFFIDir)/libGuiCoreNative.a",
                    "\(guiCoreFFIDir)/libSystem.Native.a",
                    "\(guiCoreFFIDir)/libRuntime.WorkstationGC.a",
                    "\(guiCoreFFIDir)/libaotminipal.a",
                    "\(guiCoreFFIDir)/libstdc++compat.a",
                    "\(guiCoreFFIDir)/libeventpipe-disabled.a",
                    "\(guiCoreFFIDir)/libstandalonegc-disabled.a",
                    "\(guiCoreFFIDir)/libSystem.Security.Cryptography.Native.Apple.a",
                    "\(guiCoreFFIDir)/libbootstrapperdll.o",
                ]),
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
