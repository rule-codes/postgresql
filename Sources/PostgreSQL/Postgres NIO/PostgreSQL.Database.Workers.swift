#if PostgresNIO && !os(Windows)
    internal import Thread_Executor
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization
    internal import Thread_Actor

    extension PostgreSQL.Database {
        /// The database's threads: one per connection of the pool, so a leased connection always finds one free.
        final class Workers: Sendable {
            private let workers: [Worker]
            private let idle: Mutex<[Int]>
            private let next = Atomic<Int>(0)

            init(count: Int) {
                self.workers = (0..<count).map { _ in Worker() }
                self.idle = Mutex(Array(0..<count))
            }
        }
    }

    extension PostgreSQL.Database.Workers {
        struct Lease {
            let worker: PostgreSQL.Database.Worker
            let index: Int?
        }

        func lease() -> Lease {
            if let index = idle.withLock({ $0.popLast() }) { return Lease(worker: workers[index], index: index) }
            return Lease(worker: workers[next.add(1, ordering: .relaxed).oldValue % workers.count], index: nil)
        }

        func release(_ lease: Lease) {
            if let index = lease.index { idle.withLock { $0.append(index) } }
        }
    }
#endif
