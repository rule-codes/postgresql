#if PostgresNIO && !os(Windows)
    import PostgreSQL_SQL
    import ISO_9075_Call_Level_Interface
    internal import Logging
    internal import NIOCore
    internal import NIOPosix
    internal import PostgresNIO
    internal import Synchronization

    extension PostgreSQL.Database {
        /// Set once, read from another task.
        final class Flag: Sendable {
            private let value = Atomic<Bool>(false)
        }
    }

    extension PostgreSQL.Database.Flag {
        var isSet: Bool { value.load(ordering: .acquiring) }

        func set() { value.store(true, ordering: .releasing) }
    }
#endif
