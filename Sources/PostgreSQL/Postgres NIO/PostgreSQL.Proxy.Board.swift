#if PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Proxy {
        /// What the proxy knows: how it meets a new connection, the connections through it, and how many it passed on.
        final class Board: Sendable {
            let lock = Mutex(State())
        }
    }
#endif
