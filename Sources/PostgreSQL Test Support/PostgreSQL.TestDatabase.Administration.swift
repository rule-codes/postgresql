#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import ISO_9075_Call_Level_Interface
    internal import Foundation
    internal import Cardinal
    internal import Testing

    extension PostgreSQL.TestDatabase {
        /// A connection to the server's administration database for the length of one scope: the configuration's own
        /// database, or `postgres`, which every server has, when that one does not exist.
        struct Administration {
            let configuration: PostgreSQL.Configuration
            private let connection: PostgreSQL.Database

            /// - Throws: the server's error. When no server answers at the default address and `POSTGRES_HOST` is
            ///   unset, the test is cancelled instead.
            init(configuration: PostgreSQL.Configuration) async throws {
                var single = configuration
                single.poolSize = 1
                var connection = try PostgreSQL.Database(configuration: single)
                do {
                    do {
                        _ = try await connection.read { connection in try connection.execute("SELECT 1") }
                    } catch let error as PostgreSQL.Error where error.code == .invalid.catalog {
                        await connection.close()
                        single.database = "postgres"
                        connection = try PostgreSQL.Database(configuration: single)
                        _ = try await connection.read { connection in try connection.execute("SELECT 1") }
                    }
                } catch let error as PostgreSQL.Error {
                    await connection.close()
                    let unreachable = [.connect, .timeout].contains(error.kind)
                    guard unreachable, ProcessInfo.processInfo.environment["POSTGRES_HOST"] == nil else { throw error }
                    try Test.cancel("No PostgreSQL server is reachable at the default address and POSTGRES_HOST is unset: \(error)")
                }
                self.configuration = configuration
                self.connection = connection
            }

            func close() async {
                await connection.close()
            }

            func create(_ name: ISO.`9075`.Identifier, from template: ISO.`9075`.Identifier?) async throws {
                _ = try await connection.writeWithoutTransaction { connection in
                    if let template {
                        try connection.execute("CREATE DATABASE \(name) TEMPLATE \(template)")
                    } else {
                        try connection.execute("CREATE DATABASE \(name)")
                    }
                }
            }

            func drop(_ name: ISO.`9075`.Identifier) async throws {
                _ = try await connection.writeWithoutTransaction { connection in
                    try connection.execute("DROP DATABASE IF EXISTS \(name) WITH (FORCE)")
                }
            }

            /// The database `name` on `configuration`'s server, with a pool of `poolSize`.
            func opened(_ name: ISO.`9075`.Identifier, poolSize: Cardinal) throws -> PostgreSQL.Database {
                var named = configuration
                named.database = name.name
                named.poolSize = poolSize
                return try PostgreSQL.Database(configuration: named)
            }

            /// Drops the test databases of processes that no longer run. One that cannot be dropped is left for the
            /// next sweep.
            func sweep() async throws {
                let names = try await connection.read { connection in
                    try connection.fetchAll("SELECT datname FROM pg_database") { row throws(ISO.`9075`.Error) -> String in
                        guard case .text(let name) = try row.value(at: 0) else { return "" }
                        return name
                    }
                }
                for name in names where Name.isOrphaned(name) {
                    try? await drop(ISO.`9075`.Identifier(name))
                }
            }
        }
    }
#endif
