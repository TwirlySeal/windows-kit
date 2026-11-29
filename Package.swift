// swift-tools-version: 6.2

import PackageDescription
import CompilerPluginSupport

let existentialAny: SwiftSetting = .enableUpcomingFeature("ExistentialAny")

let package = Package(
    name: "windows-kit",

    platforms: [
        .macOS(.v26)
    ],

    dependencies: [
        .package(url: "https://github.com/apple/swift-binary-parsing", "0.0.1"..<"0.1.0"),
        .package(url: "https://github.com/apple/swift-algorithms", from: "1.2.1"),
        .package(url: "https://github.com/swiftlang/swift-syntax.git", from: "602.0.0"),
        .package(url: "https://github.com/apple/swift-system", from: "1.8.0"),
        .package(url: "https://github.com/CoreOffice/XMLCoder.git", from: "0.18.0")
    ],

    targets: [
        .executableTarget(
            name: "Generator",
            dependencies: [
                .target(name: "WinMD"),
                .target(name: "Zip"),
                .target(name: "NuGet"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SystemPackage", package: "swift-system"),
            ],
            swiftSettings: [existentialAny],
        ),
        .target(
            name: "WinMD",
            dependencies: [
                .product(name: "BinaryParsing", package: "swift-binary-parsing"),
                .product(name: "Algorithms", package: "swift-algorithms"),
            ],
            swiftSettings: [existentialAny],
        ),
        .target(
            name: "NuGet",
            dependencies: [
                .product(name: "XMLCoder", package: "XMLCoder"),
            ],
            swiftSettings: [existentialAny]
        ),
        .target(
            name: "Zip",
            dependencies: [
                .product(name: "BinaryParsing", package: "swift-binary-parsing"),
            ],
            swiftSettings: [
                existentialAny,
                .enableExperimentalFeature("Lifetimes"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
