// swift-tools-version: 6.0
import PackageDescription

// WeatherCore: weather, air, Moon, holidays, calendar backgrounds — no UI.
// weather-check: self-test (`swift run weather-check`). The app and its widget are built by Xcode
// from project.yml (xcodegen), linking WeatherCore.
let package = Package(
    name: "WidgixWeather",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "WeatherCore", targets: ["WeatherCore"]),
        .executable(name: "weather-check", targets: ["weather-check"]),
    ],
    targets: [
        .target(name: "WeatherCore"),
        .executableTarget(name: "weather-check", dependencies: ["WeatherCore"]),
    ],
    swiftLanguageModes: [.v5]
)
