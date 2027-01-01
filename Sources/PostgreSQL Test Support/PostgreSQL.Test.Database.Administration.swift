#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL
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

        func create(_ name: ISO.`9075`.`2`.Identifier, from template: ISO.`9075`.`2`.Identifier?) async throws(PostgreSQL.Error) {
            if let template {
                try await run("CREATE DATABASE \(name) TEMPLATE \(template)")
            } else {
                try await run("CREATE DATABASE \(name)")
            }
        }

        func drop(_ name: ISO.`9075`.`2`.Identifier) async throws(PostgreSQL.Error) {
            try await run("DROP DATABASE IF EXISTS \(name) WITH (FORCE)")
        }

        func opened(_ name: ISO.`9075`.`2`.Identifier, poolSize: Cardinal) throws(PostgreSQL.Error) -> PostgreSQL.Database {
            var named = configuration
            named.database = name.name
            named.poolSize = poolSize
            return try PostgreSQL.Database(configuration: named)
        }

        func names() async throws(PostgreSQL.Error) -> [Swift.String] {
            let values = try await connection.read { connection throws(PostgreSQL.Error) in
                try Self.converted { () throws(ISO.`9075`.`3`.Error) in
                    try connection.fetchAll("SELECT datname FROM pg_database") { row throws(ISO.`9075`.`3`.Error) in try row.value(at: 0) }
                }
            }
            return values.compactMap { value in if case .text(let name) = value { name } else { nil } }
        }

        func sweep() async throws(PostgreSQL.Error) {
            for name in try await names() where PostgreSQL.Scratch.isOrphaned(name) {
                await remove(ISO.`9075`.`2`.Identifier(name))
            }
        }

        func discard(_ name: ISO.`9075`.`2`.Identifier) async {
            await remove(name)
            await close()
        }

        private func remove(_ name: ISO.`9075`.`2`.Identifier) async {
            do throws(PostgreSQL.Error) { try await drop(name) } catch {}
        }

        private func run(_ statement: ISO.`9075`.`2`.Fragment) async throws(PostgreSQL.Error) {
            try await connection.write(transaction: .omitted) { connection throws(PostgreSQL.Error) in
                _ = try Self.converted { () throws(ISO.`9075`.`3`.Error) in try connection.execute(statement) }
            }
        }

        private static func check(_ connection: PostgreSQL.Database) async throws(PostgreSQL.Error) {
            try await connection.read { connection throws(PostgreSQL.Error) in
                _ = try converted { () throws(ISO.`9075`.`3`.Error) in try connection.execute("SELECT 1") }
            }
        }

        private static func converted<Value>(
            _ body: () throws(ISO.`9075`.`3`.Error) -> Value
        ) throws(PostgreSQL.Error) -> Value {
            do throws(ISO.`9075`.`3`.Error) {
                return try body()
            } catch {
                throw PostgreSQL.Error(error)
            }
        }
    }
#endif
