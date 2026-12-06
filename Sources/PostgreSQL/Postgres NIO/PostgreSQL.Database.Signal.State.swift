#if PostgresNIO && !os(Windows)
    internal import Thread_Executor
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization
    internal import Thread_Actor

    extension PostgreSQL.Database.Signal {
        enum State {
            case waiting(CheckedContinuation<Void, Never>?)
            case fired
        }
    }
#endif
