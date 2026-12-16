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
        .library(name: "PostgreSQL Wire", targets: ["PostgreSQL Wire"]),
        .library(name: "PostgreSQL SQL", targets: ["PostgreSQL SQL"]),
        .library(name: "PostgreSQL", targets: ["PostgreSQL"]),
        .library(name: "PostgreSQL Migrations", targets: ["PostgreSQL Migrations"]),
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
        .package(url: "https://github.com/rule-codes/binary", branch: "main", traits: ["Serializer"]),
        .package(url: "https://github.com/rule-codes/iso-9945", branch: "main"),
        .package(url: "https://github.com/rule-codes/microsoft-windows-32", branch: "main"),
        .package(url: "https://github.com/rule-codes/iso-9075", branch: "main", traits: ["Interface"]),
        .package(url: "https://github.com/rule-codes/environment", branch: "main"),
        .package(url: "https://github.com/rule-codes/thread", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-4122", branch: "main"),
        .package(url: "https://github.com/rule-codes/tagged", branch: "main"),
        .package(url: "https://github.com/rule-codes/time", branch: "main"),
        .package(url: "https://github.com/rule-codes/cardinal", branch: "main"),
        .package(url: "https://github.com/rule-codes/difference", branch: "main"),
        .package(url: "https://github.com/rule-codes/json", branch: "main"),
        .package(url: "https://github.com/rule-codes/ietf-rfc-8259", branch: "main"),
        .package(url: "https://github.com/rule-codes/order", branch: "main"),
        .package(url: "https://github.com/rule-codes/async", branch: "main", traits: ["Semaphore"]),
        .package(url: "https://github.com/vapor/postgres-nio.git", from: "1.33.0"),
    ],
    targets: [
        // PostgreSQL's frontend/backend protocol: its messages, the framing of a byte stream, the start-up and query
        // flows as state machines, and the formats of the values the driver binds and reads. It does no I/O.
        .target(
            name: "PostgreSQL Wire",
            dependencies: [
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
                .product(name: "ISO 9075", package: "iso-9075"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "Time", package: "time"),
            ]
        ),
        // PostgreSQL's dialect as statements and expressions: placeholders, data types, arrays, JSONB, text search,
        // windows, aggregates, triggers and notifications. It runs nothing and names no engine.
        .target(
            name: "PostgreSQL SQL",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .product(name: "SQL", package: "sql"),
                .product(name: "ISO 9075", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "Tagged", package: "tagged"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Difference", package: "difference"),
                .product(name: "JSON", package: "json"),
                .product(name: "JSON Standard Library Integration", package: "json"),
                .product(name: "IETF RFC 8259", package: "ietf-rfc-8259"),
                .product(name: "Order", package: "order"),
            ]
        ),
        // The database: configuration, connections, transactions, notifications and errors, over PostgresNIO as a
        // private engine under the PostgresNIO trait.
        .target(
            name: "PostgreSQL",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .target(name: "PostgreSQL SQL"),
                .product(name: "SQL", package: "sql"),
                .product(name: "ISO 9075", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "ISO 9075 Information Schema", package: "iso-9075"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Cardinal", package: "cardinal"),
                .product(name: "Time", package: "time"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "PostgresNIO", package: "postgres-nio", condition: postgresNIO),
                .product(name: "Thread", package: "thread", condition: postgresNIO),
                .product(name: "ISO 9945 Kernel Process", package: "iso-9945", condition: postgresNIO),
                .product(name: "Environment", package: "environment"),
                .product(
                    name: "ISO 9945 Kernel Identity",
                    package: "iso-9945",
                    condition: .when(platforms: [.macOS, .macCatalyst, .iOS, .tvOS, .watchOS, .visionOS, .linux, .android, .openbsd])
                ),
                .product(
                    name: "Microsoft Windows 32 Identity",
                    package: "microsoft-windows-32",
                    condition: .when(platforms: [.windows])
                ),
                .product(name: "NIOCore", package: "swift-nio", condition: postgresNIO),
                .product(name: "NIOPosix", package: "swift-nio", condition: postgresNIO),
                .product(name: "NIOSSL", package: "swift-nio-ssl", condition: postgresNIO),
                .product(name: "Logging", package: "swift-log", condition: postgresNIO),
            ]
        ),
        // Several sets of migrations in one database, each in a schema of its own.
        .target(
            name: "PostgreSQL Migrations",
            dependencies: [
                .target(name: "PostgreSQL"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Migrations", package: "sql"),
                .product(name: "ISO 9075", package: "iso-9075"),
                .product(name: "ISO 9075 Call-Level Interface", package: "iso-9075"),
                .product(name: "Cardinal", package: "cardinal"),
            ]
        ),
        .target(
            name: "PostgreSQL Test Support",
            dependencies: [
                .target(name: "PostgreSQL"),
                .product(name: "Async Semaphore", package: "async", condition: postgresNIO),
                .product(name: "NIOCore", package: "swift-nio", condition: postgresNIO),
                .product(name: "NIOPosix", package: "swift-nio", condition: postgresNIO),
            ]
        ),
        .testTarget(
            name: "PostgreSQL Wire Tests",
            dependencies: [
                .target(name: "PostgreSQL Wire"),
                .product(name: "Byte", package: "byte"),
                .product(name: "Binary", package: "binary"),
                .product(name: "ISO 9075", package: "iso-9075"),
                .product(name: "IETF RFC 4122", package: "ietf-rfc-4122"),
                .product(name: "Time", package: "time"),
            ]
        ),
        .testTarget(
            name: "PostgreSQL Tests",
            dependencies: [
                .target(name: "PostgreSQL SQL"),
                .target(name: "PostgreSQL"),
                .target(name: "PostgreSQL Migrations"),
                .target(name: "PostgreSQL Test Support"),
                .product(name: "SQL", package: "sql"),
                .product(name: "SQL Test Support", package: "sql"),
                .product(name: "SQL Macros", package: "sql"),
                .product(name: "ISO 9945 Kernel Process", package: "iso-9945", condition: postgresNIO),
                .product(name: "SQL Migrations", package: "sql"),
                .product(name: "ISO 9075", package: "iso-9075"),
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
