#if Socket && !os(Windows)
    internal import Byte
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Proxy {
        final class Board: Sendable {
            // SAFETY: each use holds the lock for a few synchronous lines; no await inside.
            let lock = Mutex(State())
            let linked = AsyncStream.makeStream(of: PostgreSQL.Proxy.Link.self, bufferingPolicy: .bufferingOldest(1))
        }
    }

    extension PostgreSQL.Proxy.Board {
        func taking(_ chunk: [Byte]) -> PostgreSQL.Proxy.Hold? {
            guard chunk.dropFirst(4).prefix(4).map(\.bitPattern) == [0x04, 0xD2, 0x16, 0x2E] else { return nil }
            return lock.withLock { state in
                defer { state.hold = nil }
                return state.hold
            }
        }
    }
#endif
