// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "MessagePack",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "MessagePack", targets: ["MessagePack"]),
    ],
    targets: [
        .target(
            name: "MessagePack",
            path: "Sources/MessagePack"
        ),
        .executableTarget(
            name: "MessagePackBenchmark",
            dependencies: ["MessagePack"],
            path: "Sources/MessagePackBenchmark"
        ),
        .testTarget(
            name: "MessagePackTests",
            dependencies: ["MessagePack"],
            path: "Tests/MessagePackTests"
        ),
        .testTarget(
            name: "ConformanceTests",
            dependencies: ["MessagePack"],
            path: "Tests/Conformance",
            resources: [
                .copy("msgpack-test-suite"),
            ]
        ),
    ]
)
