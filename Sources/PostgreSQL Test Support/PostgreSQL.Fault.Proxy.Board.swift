#if PostgresNIO && !os(Windows)
    internal import PostgreSQL
    internal import Synchronization

    extension PostgreSQL.Fault.Proxy {
        /// What the proxy knows: the fault in place, the connections through it, and how many it passed on.
        final class Board: Sendable {
            let lock = Mutex(State())
        }
    }
#endif
