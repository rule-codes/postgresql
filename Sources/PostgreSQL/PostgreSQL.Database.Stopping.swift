#if Socket && !os(Windows)
    internal import Synchronization
    internal import PostgreSQL_SQL

    extension PostgreSQL.Database {
        struct Stopping: ~Copyable, Sendable {
            // SAFETY: started from a cancellation handler, which is synchronous; no await inside.
            private let task = Mutex<Task<Bool, Never>?>(nil)
        }
    }

    extension PostgreSQL.Database.Stopping {
        func start(_ work: @escaping @Sendable () async -> Bool) {
            task.withLock { task in
                if task == nil { task = Task { await work() } }
            }
        }

        func ended() async -> Bool {
            await task.withLock { $0 }?.value ?? true
        }
    }
#endif
