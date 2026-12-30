#if Socket && !os(Windows)
    internal import Byte
    internal import Ownership
    internal import PostgreSQL
    internal import PostgreSQL_SQL
    internal import Socket
    internal import Stream
    internal import Synchronization

    extension PostgreSQL.Proxy.Link {
        struct Relaying {
            var tasks: [Task<Void, Never>] = []
            var isEnded = false
        }
    }
#endif
