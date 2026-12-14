// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Notifier",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "Notifier", targets: ["Notifier"])],
    targets: [
        .executableTarget(name: "Notifier"),
        .testTarget(name: "NotifierTests", dependencies: ["Notifier"])
    ]
)
