#if Socket && !os(Windows)
    internal import Byte
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Proxy {
        final class Board: Sendable {
            // SAFETY: read and written from NIO channel handlers, which are synchronous; no await inside.
            let lock = Mutex(State())
        }
    }

    extension PostgreSQL.Proxy.Board {
        func taking(_ chunk: [Byte]) -> PostgreSQL.Proxy.Hold? {
            guard chunk.count >= 8, chunk[4..<8].map(\.bitPattern) == [0x04, 0xD2, 0x16, 0x2E] else { return nil }
            return lock.withLock { state in
                defer { state.hold = nil }
                return state.hold
            }
        }
    }
#endif
