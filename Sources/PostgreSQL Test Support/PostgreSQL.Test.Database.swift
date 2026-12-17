#if (PostgresNIO || Socket) && !os(Windows)
    public import PostgreSQL
    internal import Async_Semaphore
    internal import ISO_9075_Call_Level_Interface

    extension PostgreSQL.Test {
        public enum Database {}
    }

    extension PostgreSQL.Test.Database {
        @TaskLocal public static var current: PostgreSQL.Database?

        public static var database: PostgreSQL.Database {
            guard let current else {
                preconditionFailure("PostgreSQL.Test.Database.database is available inside a suite marked .postgreSQL(…) only")
            }
            return current
        }

        public static let limit = 16

        static let slots = Async.Semaphore(capacity: Cardinal(UInt(limit)))

        @TaskLocal static var template: ISO.`9075`.Identifier?

        @TaskLocal static var server: PostgreSQL.Configuration?

        public static func drop() async throws(PostgreSQL.Error) {
            guard let server else {
                preconditionFailure("PostgreSQL.Test.Database.drop() is available inside a suite marked .postgreSQL(…) only")
            }
            let administration = try await Administration(configuration: server)
            do throws(PostgreSQL.Error) {
                try await administration.drop(ISO.`9075`.Identifier(database.configuration.database))
            } catch {
                await administration.close()
                throw error
            }
            await administration.close()
        }
    }
#endif
