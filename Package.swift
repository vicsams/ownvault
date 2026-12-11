// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OwnVault",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "OwnVault", targets: ["OwnVaultApp"]),
        .library(name: "VaultCrypto", targets: ["VaultCrypto"]),
        .library(name: "VaultStorage", targets: ["VaultStorage"]),
        .library(name: "VaultSystem", targets: ["VaultSystem"])
    ],
    targets: [
        .target(
            name: "CArgon2",
            path: "Sources/CArgon2",
            exclude: ["LICENSE-ARGON2"],
            publicHeadersPath: "include",
            cSettings: [
                .headerSearchPath("."),
                .headerSearchPath("blake2"),
                .unsafeFlags(["-O3"])
            ]
        ),
        .target(
            name: "VaultCrypto",
            dependencies: ["CArgon2"],
            path: "Sources/VaultCrypto"
        ),
        .target(
            name: "VaultStorage",
            dependencies: ["VaultCrypto"],
            path: "Sources/VaultStorage",
            linkerSettings: [
                .linkedLibrary("sqlite3")
            ]
        ),
        .target(
            name: "VaultSystem",
            dependencies: ["VaultCrypto"],
            path: "Sources/VaultSystem",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("LocalAuthentication"),
                .linkedFramework("Security")
            ]
        ),
        .executableTarget(
            name: "OwnVaultApp",
            dependencies: [
                "VaultCrypto",
                "VaultStorage",
                "VaultSystem"
            ],
            path: "Sources/OwnVaultApp"
        ),
        .testTarget(
            name: "VaultCryptoTests",
            dependencies: ["VaultCrypto"],
            path: "Tests/VaultCryptoTests"
        ),
        .testTarget(
            name: "VaultStorageTests",
            dependencies: ["VaultStorage", "VaultCrypto"],
            path: "Tests/VaultStorageTests"
        )
    ]
)
