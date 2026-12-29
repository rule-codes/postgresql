#if Socket && !os(Windows)
    public import PostgreSQL
    public import PostgreSQL_SQL
    internal import PostgreSQL_Scratch

    extension PostgreSQL.Test {
        public enum Database {}
    }

    extension PostgreSQL.Test.Database {
        @TaskLocal public static var current: PostgreSQL.Database?

        public static var database: PostgreSQL.Database {
            get throws(PostgreSQL.Error) {
                guard let current else { throw outside }
                return current
            }
        }

        private static var outside: PostgreSQL.Error {
            PostgreSQL.Error(kind: .connect, message: "a test database is there inside a test marked .postgreSQL(…) only")
        }

        public static let limit = PostgreSQL.Scratch.slots.limit

        @TaskLocal static var template: ISO.`9075`.`2`.Identifier?

        @TaskLocal static var server: PostgreSQL.Configuration?

        public static func drop() async throws(PostgreSQL.Error) {
            guard let server else { throw outside }
            let name = ISO.`9075`.`2`.Identifier(try database.configuration.database)
            let administration = try await Administration(configuration: server)
            do throws(PostgreSQL.Error) {
                try await administration.drop(name)
            } catch {
                await administration.close()
                throw error
            }
            await administration.close()
        }
    }
#endif
