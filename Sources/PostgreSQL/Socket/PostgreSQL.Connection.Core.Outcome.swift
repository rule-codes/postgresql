#if Socket && !PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Connection.Core {
        enum Outcome {}
    }
#endif
