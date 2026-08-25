// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "BatteryBoard",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "BatteryCore", targets: ["BatteryCore"]),
        .executable(name: "BatteryBoard", targets: ["BatteryBoard"]),
        .executable(name: "BatteryProbe", targets: ["BatteryProbe"]),
    ],
    targets: [
        .target(name: "BatteryCore"),
        .executableTarget(name: "BatteryBoard", dependencies: ["BatteryCore"]),
        .executableTarget(name: "BatteryProbe", dependencies: ["BatteryCore"]),
        .testTarget(name: "BatteryCoreTests", dependencies: ["BatteryCore"]),
    ]
)
