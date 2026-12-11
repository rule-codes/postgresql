#if PostgresNIO && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Test.Database.Slots {
        struct State {
            var free: Int
            var waiting: [CheckedContinuation<Void, Never>] = []
        }
    }
#endif
