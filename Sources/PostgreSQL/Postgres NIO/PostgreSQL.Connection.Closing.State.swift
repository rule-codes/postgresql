#if PostgresNIO && !os(Windows)
    internal import Synchronization

    extension PostgreSQL.Connection.Closing {
        enum State: Sendable {
            /// The connection is open; the closure fails the statement that waits, when one does.
            case open((@Sendable () -> Void)?)
            case closed
        }
    }
#endif
