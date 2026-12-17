#if Socket && !PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database.Pool {

        enum Handoff: Sendable {
            case session(PostgreSQL.Session)
            case slot
            case expired
            case cancelled
            case closed
        }
    }
#endif
