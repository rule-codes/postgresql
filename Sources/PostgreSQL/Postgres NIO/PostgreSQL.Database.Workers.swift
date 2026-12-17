#if (PostgresNIO || Socket) && !os(Windows)
    internal import Thread
    internal import ISO_9075_Call_Level_Interface
    internal import PostgreSQL_SQL
    internal import Synchronization

    extension PostgreSQL.Database {
        final class Workers: Sendable {
            private let workers: [Worker]
            // swift-linter:disable:next lock without reason
            // REASON: leased and released on synchronous statement paths, the release in a defer; no await inside.
            private let idle: Mutex<[Int]>
            private let next = Atomic<Int>(0)

            init(count: Int) {
                self.workers = (0..<count).map { _ in Worker() }
                self.idle = Mutex(Array(0..<count))
            }
        }
    }

    extension PostgreSQL.Database.Workers {

        func lease() -> Lease {
            if let index = idle.withLock({ $0.popLast() }) { return Lease(worker: workers[index], index: index) }
            return Lease(worker: workers[next.add(1, ordering: .relaxed).oldValue % workers.count], index: nil)
        }

        func release(_ lease: Lease) {
            if let index = lease.index { idle.withLock { $0.append(index) } }
        }
    }
#endif
