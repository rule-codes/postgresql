#if (PostgresNIO || Socket) && !os(Windows)
    internal import Synchronization

    extension PostgreSQL.Connection.Closing {
        enum State: Sendable {
            case open((@Sendable () -> Void)?)
            case closed
        }
    }
#endif
