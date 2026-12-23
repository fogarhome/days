// swift-tools-version: 6.2
// Solo plataformas Apple: SwiftUI y HealthKit. La lógica pura vive en ../DaysCore.
import PackageDescription

let package = Package(
    name: "DaysApple",
    platforms: [.iOS(.v26), .watchOS(.v26)],
    products: [
        .library(name: "DesignSystem", targets: ["DesignSystem"]),
        .library(name: "HealthKitBridge", targets: ["HealthKitBridge"]),
    ],
    dependencies: [.package(path: "../DaysCore")],
    targets: [
        .target(name: "DesignSystem"),
        .target(name: "HealthKitBridge", dependencies: [
            .product(name: "AppCore", package: "DaysCore"),
            .product(name: "HealthScores", package: "DaysCore"),
        ]),
        .testTarget(name: "DesignSystemTests", dependencies: ["DesignSystem"]),
    ]
)
