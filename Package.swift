// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DanyalgilIsland",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        // Lê/controla mídia de QUALQUER app (navegador, YouTube Music, Spotify…)
        // mesmo nas versões do macOS em que a Apple restringiu o MediaRemote.
        .package(
            url: "https://github.com/ejbills/mediaremote-adapter.git",
            revision: "cf30c4f1af29b5829d859f088f8dbdf12611a046"
        )
    ],
    targets: [
        .executableTarget(
            name: "DanyalgilIsland",
            dependencies: [
                .product(name: "MediaRemoteAdapter", package: "mediaremote-adapter")
            ],
            path: "Sources/DanyalgilIsland",
            resources: [.process("Resources")],
            swiftSettings: [.define("DEBUG", .when(configuration: .debug))]
        )
    ]
)
