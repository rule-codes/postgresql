#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import Cardinal
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_Scratch

    extension PostgreSQL.Test.Database {
        struct Administration {
            let configuration: PostgreSQL.Configuration
            private let connection: PostgreSQL.Database

            init(configuration: PostgreSQL.Configuration) async throws(PostgreSQL.Error) {
                var single = configuration
                single.poolSize = 1
                var connection = try PostgreSQL.Database(configuration: single)
                do throws(PostgreSQL.Error) {
                    do throws(PostgreSQL.Error) {
                        try await Self.check(connection)
                    } catch  where error.code == .invalid.catalog {
                        await connection.close()
                        single.database = "postgres"
                        connection = try PostgreSQL.Database(configuration: single)
                        try await Self.check(connection)
                    }
                } catch {
                    await connection.close()
                    throw error
                }
                self.configuration = configuration
                self.connection = connection
            }
        }
    }

    extension PostgreSQL.Test.Database.Administration {
        func close() async {
            await connection.close()
        }

        func create(_ name: ISO.`9075`.Identifier, from template: ISO.`9075`.Identifier?) async throws(PostgreSQL.Error) {
            if let template {
                try await run("CREATE DATABASE \(name) TEMPLATE \(template)")
            } else {
                try await run("CREATE DATABASE \(name)")
            }
        }

        func drop(_ name: ISO.`9075`.Identifier) async throws(PostgreSQL.Error) {
            try await run("DROP DATABASE IF EXISTS \(name) WITH (FORCE)")
        }

        func opened(_ name: ISO.`9075`.Identifier, poolSize: Cardinal) throws(PostgreSQL.Error) -> PostgreSQL.Database {
            var named = configuration
            named.database = name.name
            named.poolSize = poolSize
            return try PostgreSQL.Database(configuration: named)
        }

        func sweep() async throws(PostgreSQL.Error) {
            let names = try await connection.read { connection throws(PostgreSQL.Error) -> [String] in
                do throws(ISO.`9075`.Error) {
                    return try connection.fetchAll("SELECT datname FROM pg_database") {
                        row throws(ISO.`9075`.Error) -> String in
                        guard case .text(let name) = try row.value(at: 0) else { return "" }
                        return name
                    }
                } catch {
                    throw PostgreSQL.Error(error)
                }
            }
            for name in names where PostgreSQL.Scratch.isOrphaned(name) {
                do throws(PostgreSQL.Error) {
                    try await drop(ISO.`9075`.Identifier(name))
                } catch {}
            }
        }

        func discard(_ name: ISO.`9075`.Identifier) async {
            do throws(PostgreSQL.Error) {
                try await drop(name)
            } catch {}
            await close()
        }

        private func run(_ statement: ISO.`9075`.Fragment) async throws(PostgreSQL.Error) {
            try await connection.write(transaction: .omitted) { connection throws(PostgreSQL.Error) in
                do throws(ISO.`9075`.Error) {
                    _ = try connection.execute(statement)
                } catch {
                    throw PostgreSQL.Error(error)
                }
            }
        }

        private static func check(_ connection: PostgreSQL.Database) async throws(PostgreSQL.Error) {
            try await connection.read { connection throws(PostgreSQL.Error) in
                do throws(ISO.`9075`.Error) {
                    _ = try connection.execute("SELECT 1")
                } catch {
                    throw PostgreSQL.Error(error)
                }
            }
        }
    }
#endif
