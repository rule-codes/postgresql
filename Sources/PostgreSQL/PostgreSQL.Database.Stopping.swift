#if Socket && !os(Windows)
    internal import Synchronization
    internal import PostgreSQL_SQL

    extension PostgreSQL.Database {
        final class Stopping: Sendable {
            // swift-linter:disable:next lock without reason
            // REASON: started from a cancellation handler, which is synchronous; no await inside.
            private let task = Mutex<Task<Void, Never>?>(nil)
        }
    }

    extension PostgreSQL.Database.Stopping {
        func start(_ work: @escaping @Sendable () async -> Void) {
            task.withLock { task in
                if task == nil { task = Task { await work() } }
            }
        }

        func ended() async {
            await task.withLock { $0 }?.value
        }
    }
#endif
