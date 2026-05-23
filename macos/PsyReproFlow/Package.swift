// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "PsyReproFlow",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "PsyReproFlow", targets: ["PsyReproFlow"])
    ],
    targets: [
        .executableTarget(
            name: "PsyReproFlow",
            path: "Sources/PsyReproFlow"
        )
    ]
)
