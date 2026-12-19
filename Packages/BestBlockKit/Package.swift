// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "BestBlockKit",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        // Lightweight: settings, site rules, blocker identifiers. Safe to link from every extension.
        .library(name: "BestBlockCore", targets: ["BestBlockCore"]),
        // Heavy: filter download + conversion (AdGuard SafariConverterLib). Host app only: too big
        // for an extension's memory limit.
        .library(name: "BestBlockKit", targets: ["BestBlockKit"]),
    ],
    dependencies: [
        .package(url: "https://github.com/AdguardTeam/SafariConverterLib.git", exact: "4.3.2"),
    ],
    targets: [
        .target(name: "BestBlockCore"),
        .target(
            name: "BestBlockKit",
            dependencies: [
                "BestBlockCore",
                .product(name: "ContentBlockerConverter", package: "SafariConverterLib"),
            ]
        ),
        .testTarget(
            name: "BestBlockKitTests",
            dependencies: ["BestBlockKit", "BestBlockCore"]
        ),
    ]
)
