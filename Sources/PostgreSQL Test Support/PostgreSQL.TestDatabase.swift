#if PostgresNIO && !os(Windows)
    public import PostgreSQL
    internal import ISO_9075_Call_Level_Interface
    internal import Async_Semaphore

    extension PostgreSQL {
        /// A database of its own for each test, on the server a configuration names, given by the trait
        /// ``Testing/Trait/postgreSQL(configuration:seed:)`` and read inside the test as ``database``.
        public enum TestDatabase {
            /// The database of the test that is running.
            @TaskLocal public static var current: PostgreSQL.Database?

            public static var database: PostgreSQL.Database {
                guard let current else {
                    preconditionFailure("PostgreSQL.TestDatabase.database is available inside a suite marked .postgreSQL(…) only")
                }
                return current
            }

            /// How many test databases one process holds open at once. Swift Testing runs every test at once unless
            /// told otherwise, and each database holds connections of its own, so a test past this waits for one to end.
            public static let limit = 16

            static let slots = Async.Semaphore.init(capacity: Cardinal(UInt(clamping: limit)))

            /// The seeded template the suite's tests are copied from.
            @TaskLocal static var template: ISO.`9075`.Identifier?

            /// The configuration the trait was given, whose database administers the test databases.
            @TaskLocal static var server: PostgreSQL.Configuration?
        }
    }

    extension PostgreSQL.TestDatabase {
        /// Drops the running test's database now, closing what is connected to it: for a test of what happens when a
        /// database disappears. The trait's own drop then finds nothing to drop.
        public static func drop() async throws {
            guard let server else {
                preconditionFailure("PostgreSQL.TestDatabase.drop() is available inside a suite marked .postgreSQL(…) only")
            }
            let administration = try await Administration(configuration: server)
            do {
                try await administration.drop(ISO.`9075`.Identifier(database.configuration.database))
            } catch {
                await administration.close()
                throw error
            }
            await administration.close()
        }
    }
#endif
