#if Socket && !os(Windows)
    internal import Thread
    internal import ISO_9075_3
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Workers: Sendable {
            // SAFETY: leased and released on synchronous statement paths; no await inside.
            private let idle = Mutex<[Worker]>([])
        }
    }

    extension PostgreSQL.Database.Workers {

        func lease() -> PostgreSQL.Database.Worker {
            idle.withLock { $0.popLast() } ?? PostgreSQL.Database.Worker()
        }

        func release(_ worker: PostgreSQL.Database.Worker) {
            idle.withLock { $0.append(worker) }
        }
    }
#endif
