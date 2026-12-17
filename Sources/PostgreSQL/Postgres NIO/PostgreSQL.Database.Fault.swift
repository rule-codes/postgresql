#if (PostgresNIO || Socket) && !os(Windows)
    internal import Thread
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        enum Fault<Thrown: Swift.Error>: Swift.Error {
            case database(PostgreSQL.Error)
            case body(Thrown, original: PostgreSQL.Error?)
        }
    }
#endif
