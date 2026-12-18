// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FrameBridge",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "Hardware",
                linkerSettings: [.linkedFramework("CoreFoundation"), .linkedFramework("CoreVideo"), .linkedFramework("Accelerate")]),
        .target(name: "VirtualDesktop",
                cSettings: [.unsafeFlags(["-fobjc-arc"])],
                linkerSettings: [.linkedFramework("Foundation"), .linkedFramework("CoreGraphics"), .linkedFramework("ColorSync")]),
        .executableTarget(name: "Probe", dependencies: ["Hardware"]),
        .executableTarget(name: "FrameBridge", dependencies: ["Hardware", "VirtualDesktop"])
    ],
    swiftLanguageModes: [.v5],
    cxxLanguageStandard: .cxx17
)
