// swift-tools-version: 6.2
// Lógica pura: compila y se prueba en Linux (servidor) y en macOS. Nada de SwiftUI, UIKit ni HealthKit aquí.
import PackageDescription

let package = Package(
    name: "DaysCore",
    platforms: [.iOS(.v26), .watchOS(.v26), .macOS(.v26)],
    products: [
        .library(name: "AppCore", targets: ["AppCore"]),
        .library(name: "PlanKit", targets: ["PlanKit"]),
        .library(name: "HealthScores", targets: ["HealthScores"]),
        .library(name: "FogarClient", targets: ["FogarClient"]),
        .library(name: "Dictado", targets: ["Dictado"]),
        .library(name: "WatchFalso", targets: ["WatchFalso"]),
        .executable(name: "perfil-salud", targets: ["perfil-salud"]),
    ],
    targets: [
        .target(name: "Dictado"),
        .target(name: "AppCore"),
        .target(name: "PlanKit", dependencies: ["AppCore"]),
        .target(name: "HealthScores", dependencies: ["AppCore"]),
        .target(name: "FogarClient", dependencies: ["AppCore"]),
        .target(name: "WatchFalso", dependencies: ["AppCore"]),
        .executableTarget(name: "perfil-salud", dependencies: ["WatchFalso"]),
        .testTarget(name: "AppCoreTests", dependencies: ["AppCore"]),
        .testTarget(name: "PlanKitTests", dependencies: ["PlanKit"]),
        .testTarget(name: "HealthScoresTests", dependencies: ["HealthScores", "AppCore", "WatchFalso"]),
        .testTarget(name: "FogarClientTests", dependencies: ["FogarClient"]),
        .testTarget(name: "DictadoTests", dependencies: ["Dictado"]),
        .testTarget(name: "WatchFalsoTests", dependencies: ["WatchFalso"]),
    ]
)

// También en Debug: sin optimizar, los cálculos de un año de Salud tardan varias veces más.
for target in package.targets where ["AppCore", "HealthScores", "WatchFalso"].contains(target.name) {
    target.swiftSettings = (target.swiftSettings ?? []) + [.unsafeFlags(["-O"], .when(configuration: .debug))]
}
