// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Clappin",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Clappin",
            path: "Sources/Clappin"
        )
    ]
)
