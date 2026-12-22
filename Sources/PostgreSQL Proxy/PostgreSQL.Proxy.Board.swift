#if Socket && !os(Windows)
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Proxy {
        final class Board: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: read and written from NIO channel handlers, which are synchronous; no await inside.
            let lock = Mutex(State())
        }
    }
#endif
