#if (PostgresNIO || Socket) && !os(Windows)
    internal import Thread
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database.Signal {
        enum State {
            case waiting(CheckedContinuation<Void, Never>?)
            case fired
        }
    }
#endif
