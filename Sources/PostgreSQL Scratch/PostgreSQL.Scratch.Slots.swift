#if Socket && !os(Windows)
    package import Async_Semaphore
    package import Cardinal
    internal import PostgreSQL_SQL

    extension PostgreSQL.Scratch {
        package struct Slots: Sendable {
            package let limit: Cardinal

            package let permits: Async.Semaphore

            private let turnstile = Async.Semaphore(capacity: .one)

            package init(limit: Cardinal) {
                self.limit = limit
                self.permits = Async.Semaphore(capacity: limit)
            }
        }
    }

    extension PostgreSQL.Scratch.Slots {
        package func take(_ count: Cardinal) async throws(Async.Semaphore.Error) {
            try await turnstile.wait()
            defer { turnstile.signal() }
            var taken = Cardinal.zero
            while taken < count {
                do throws(Async.Semaphore.Error) {
                    try await permits.wait()
                } catch {
                    give(taken)
                    throw error
                }
                taken = taken.add.saturating(.one)
            }
        }

        package func give(_ count: Cardinal) {
            for _ in 0..<Int(clamping: count) { permits.signal() }
        }
    }
#endif
