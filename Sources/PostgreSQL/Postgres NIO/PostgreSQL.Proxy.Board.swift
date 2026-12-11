#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Proxy {
        final class Board: Sendable {
            let lock = Mutex(State())
        }
    }
#endif
