// swift-tools-version: 6.4

import PackageDescription

let postgresNIO: TargetDependencyCondition? = .when(
    platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .wasi, .openbsd],
    traits: ["PostgresNIO"]
)

let package = Package(
    name: "postgresql",
    platforms: [
        .macOS(.v27),
        .iOS(.v27),
        .tvOS(.v27),
        .watchOS(.v27),
        .visionOS(.v27),
    ],
    products: [
        .library(name: "PostgreSQL SQL", targets: ["PostgreSQL SQL"]),
        .library(name: "PostgreSQL", targets: ["PostgreSQL"]),
        .library(name: "PostgreSQL Test Support", targets: ["PostgreSQL Test Support"]),
    ],
    traits: [
        .trait(
            name: "PostgresNIO",
            description: "Connection, pools, transactions, notifications and decoding over PostgresNIO; not on Windows, where PostgresNIO does not build"
        ),
        .trait(name: "Tagged", description: "PostgreSQL conformances for Tagged"),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-log.git", from: "1.17.0"),
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.81.0"),
        .package(url: "https://github.com/apple/swift-nio-ssl.git", from: "2.29.0"),
        .package(
            url: "https://github.com/rule-codes/sql",
            branch: "main",
            traits: [.trait(name: "Tagged", condition: .when(traits: ["Tagged"]))]
        ),
        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
        .package(url: "https://github.com/rule-codes/async", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9945", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4122", branch: "main"),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/difference", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(url: "https://github.com/vapor/postgres-nio.git", from: "1.33.0"),
    ],
    targets: [
        // PostgreSQL's dialect as statements and expressions: placeholders, data types, arrays, JSONB, text search,
        // windows, aggregates, triggers and notifications. It runs nothing and names no engine.
        .target(
            name: "PostgreSQL SQL",
            dependencies: [
                .product(name: "SQL", package: "sql"),
                .product(name: "ISO 9075 Foundation", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Difference", package: "difference"),
                .product(name: "JSON", package: "json"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
            ]
        ),
        // The database: configuration, connections, transactions, notifications and errors, over PostgresNIO as a
        // private engine under the PostgresNIO trait.
        .target(
            name: "PostgreSQL",
            dependencies: [
                .target(name: "PostgreSQL SQL"),
                .product(name: "SQL", package: "sql"),
                .product(name: "ISO 9075 Foundation", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "ISO 9075 Information Schema", package: "iso-9075"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "PostgresNIO", package: "postgres-nio", condition: postgresNIO),
                .product(name: "Thread Executor", package: "thread", condition: postgresNIO),
                .product(name: "Thread Actor", package: "thread", condition: postgresNIO),
                .product(name: "NIOCore", package: "swift-nio", condition: postgresNIO),
                .product(name: "NIOPosix", package: "swift-nio", condition: postgresNIO),
                .product(name: "NIOSSL", package: "swift-nio-ssl", condition: postgresNIO),
                .product(name: "Logging", package: "swift-log", condition: postgresNIO),
            ]
        ),
        .target(
            name: "PostgreSQL Test Support",
            dependencies: [
                .target(name: "PostgreSQL"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Test Support", package: "sql"),
                .product(name: "ISO 9075 Foundation", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Async Semaphore", package: "async", condition: postgresNIO),
                .product(name: "ISO 9945 Kernel Process", package: "iso-9945", condition: postgresNIO),
                .product(name: "NIOCore", package: "swift-nio", condition: postgresNIO),
                .product(name: "NIOPosix", package: "swift-nio", condition: postgresNIO),
            ]
        ),
        .testTarget(
            name: "PostgreSQL Tests",
            dependencies: [
                .target(name: "PostgreSQL SQL"),
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL Test Support"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Test Support", package: "sql"),
                .product(name: "SQL Macros", package: "sql"),
                .product(name: "ISO 9945 Kernel Process", package: "iso-9945", condition: postgresNIO),
                .product(name: "SQL Migrations", package: "sql"),
                .product(name: "ISO 9075 Foundation", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "PostgresNIO", package: "postgres-nio", condition: postgresNIO),
                .product(name: "NIOPosix", package: "swift-nio", condition: postgresNIO),
                .product(name: "Logging", package: "swift-log", condition: postgresNIO),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Difference", package: "difference"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)

for target in package.targets where ![.system, .binary, .plugin, .macro].contains(target.type) {
    target.swiftSettings =
        (target.swiftSettings ?? []) + [
            .strictMemorySafety(),
            .enableUpcomingFeature("ExistentialAny"),
            .enableUpcomingFeature("InternalImportsByDefault"),
            .enableUpcomingFeature("MemberImportVisibility"),
            .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
            .enableUpcomingFeature("InferIsolatedConformances"),
            .enableExperimentalFeature("Lifetimes"),
            .treatAllWarnings(as: .error),
        ]
}
