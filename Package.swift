// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WeatherBar",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "WeatherBar", targets: ["WeatherBar"])],
    targets: [
        .target(name: "WeatherCore"),
        .executableTarget(name: "WeatherBar", dependencies: ["WeatherCore"]),
        .testTarget(name: "WeatherCoreTests", dependencies: ["WeatherCore"]),
    ]
)
