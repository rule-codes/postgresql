#if Socket && !PostgresNIO && !os(Windows)
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database.Pool {
        struct State: ~Copyable {
            var idle: [PostgreSQL.Session] = []
            var count = 0
            var waiters: [(id: Int, continuation: CheckedContinuation<Handoff, Never>)] = []
            var next = 0
            var closed = false
        }
    }
#endif
