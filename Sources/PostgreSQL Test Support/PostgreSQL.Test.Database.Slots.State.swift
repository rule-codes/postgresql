#if PostgresNIO && !os(Windows)
    internal import PostgreSQL

    extension PostgreSQL.Test.Database.Slots {
        /// The slots free, and the tests that wait, longest first.
        struct State {
            var free: Int
            var waiting: [CheckedContinuation<Void, Never>] = []
        }
    }
#endif
