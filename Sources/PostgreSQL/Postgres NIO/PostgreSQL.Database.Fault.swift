#if PostgresNIO && !os(Windows)
    internal import Thread_Executor
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization
    internal import Thread_Actor

    extension PostgreSQL.Database {
        /// What a scope failed with: the database's own failure, or what the body threw. A body that let one of the
        /// connection's errors out carries the ``PostgreSQL/Error`` that error was, SQLSTATE code included.
        enum Fault<Thrown: Swift.Error>: Swift.Error {
            case database(PostgreSQL.Error)
            case body(Thrown, original: PostgreSQL.Error?)
        }
    }
#endif
